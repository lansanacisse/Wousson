import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/errors/user_message.dart';
import '../../../core/i18n/l10n.dart';
import '../data/hosted_overlay.dart';
import '../domain/billing.dart';
import 'billing_providers.dart';

/// Ou en est le reglement que le client vient de lancer.
enum CheckoutPhase {
  /// Rien en cours.
  idle,

  /// Le serveur prepare la transaction.
  preparing,

  /// La page de paiement est ouverte.
  paying,

  /// Le client a paye ou ferme : on attend que le SERVEUR le dise.
  confirming,

  /// Le serveur a enregistre le paiement.
  confirmed,

  /// Le paiement n'a pas abouti.
  failed,

  /// Le serveur est injoignable : on ne sait pas.
  offline,
}

enum CheckoutProblem {
  /// Le serveur a refuse ou n'a pas pu preparer le paiement.
  prepare,

  /// La page de paiement n'a pas pu s'ouvrir.
  overlayUnavailable,

  /// Le serveur n'a rendu aucune page a ouvrir, ou le fournisseur a
  /// repondu par une erreur : message unique, jamais une reference.
  openFailed,

  /// Le fournisseur a refuse le paiement.
  declined,

  /// La page a montre un refus et s'est fermee ; le serveur n'a enregistre
  /// aucun reglement. On dit ce qu'il sait : rien n'a ete paye.
  notCompleted,
}

class CheckoutState {
  const CheckoutState({
    this.phase = CheckoutPhase.idle,
    this.reference,
    this.problem,
    this.message,
    this.waitedLong = false,
  });

  final CheckoutPhase phase;
  final String? reference;
  final CheckoutProblem? problem;

  /// Le message du serveur, ecrit pour etre lu.
  final String? message;

  /// La verification dure plus que d'ordinaire : on le dit, on ne conclut pas.
  final bool waitedLong;

  bool get busy =>
      phase == CheckoutPhase.preparing ||
      phase == CheckoutPhase.paying ||
      phase == CheckoutPhase.confirming;
}

/// Delai entre deux lectures du serveur. Remplace en test.
final checkoutPollDelayProvider = Provider<Duration>(
  (ref) => const Duration(seconds: 3),
);

/// La page de paiement en superposition (Web seulement).
final hostedOverlayProvider = Provider<HostedOverlay>(
  (ref) => createHostedOverlay(),
);

/// Ouvre une adresse dans le navigateur du systeme. Remplace en test.
final externalUrlOpenerProvider = Provider<Future<bool> Function(Uri)>(
  (ref) =>
      (url) => launchUrl(url, mode: LaunchMode.externalApplication),
);

/// Lance un reglement et dit honnetement ou il en est.
///
/// ELLE NE DIT JAMAIS « PAYE » D'ELLE-MEME. La fermeture de la page de
/// paiement ne prouve rien : l'etat `confirmed` n'existe que si le serveur
/// relu montre un reglement enregistre par le webhook signe.
final checkoutControllerProvider =
    NotifierProvider.autoDispose<CheckoutController, CheckoutState>(
      CheckoutController.new,
    );

class CheckoutController extends Notifier<CheckoutState> {
  /// Environ deux minutes a trois secondes d'ecart.
  static const int _maxReads = 40;

  /// Au-dela, l'ecran dit que cela prend du temps, sans conclure.
  static const int _longWait = 10;

  bool _polling = false;

  @override
  CheckoutState build() => const CheckoutState();

  Future<void> start({required String provider, required String locale}) async {
    if (state.busy) return;
    state = const CheckoutState(phase: CheckoutPhase.preparing);

    final CheckoutIntent intent;
    try {
      intent = await ref
          .read(billingRepositoryProvider)
          .startCheckout(planCode: kDefaultPlanCode, provider: provider);
    } on Object catch (error) {
      final failure = describeFailure(
        error,
        action: currentL10n.billPrepareFailedAction,
      );
      // 502 et 503 : la page de paiement n'a pas pu s'ouvrir.
      final serveur = failure.kind == FailureKind.server;
      state = CheckoutState(
        phase: failure.kind == FailureKind.network
            ? CheckoutPhase.offline
            : CheckoutPhase.failed,
        problem: serveur ? CheckoutProblem.openFailed : CheckoutProblem.prepare,
        message: serveur ? null : failure.message,
      );
      return;
    }

    if (!ref.mounted) return;
    ref
      ..invalidate(subscriptionPaymentsProvider)
      ..invalidate(subscriptionStateProvider);

    final reference = intent.reference;
    final overlay = ref.read(hostedOverlayProvider);
    final url = intent.checkoutUrl;

    if (overlay.isSupported && intent.overlay != null) {
      state = CheckoutState(phase: CheckoutPhase.paying, reference: reference);
      final outcome = await overlay.open(intent.overlay!, locale: locale);
      if (!ref.mounted) return;
      switch (outcome) {
        case OverlayOutcome.completed:
          await _confirm(reference);
        case OverlayOutcome.closed:
          // Fermee sans payer : une seule lecture, au cas ou le paiement
          // serait passe juste avant la fermeture.
          await _readOnce(reference);
        case OverlayOutcome.declined:
          await _readOnce(reference, declinedInPage: true);
        case OverlayOutcome.unavailable:
          if (url != null) {
            await _openBrowser(url, reference);
          } else {
            state = CheckoutState(
              phase: CheckoutPhase.failed,
              reference: reference,
              problem: CheckoutProblem.overlayUnavailable,
            );
          }
      }
      return;
    }

    if (intent.hosted && url != null) {
      await _openBrowser(url, reference);
      return;
    }

    // PAS DE PAGE A OUVRIR : on le dit. La reference reste interne, le
    // client n'a rien a dicter ni a recopier.
    state = CheckoutState(
      phase: CheckoutPhase.failed,
      reference: reference,
      problem: CheckoutProblem.openFailed,
    );
  }

  /// Android et iOS : le navigateur du systeme, jamais un paiement dans
  /// l'application.
  Future<void> _openBrowser(String url, String reference) async {
    state = CheckoutState(phase: CheckoutPhase.paying, reference: reference);
    final opened = await ref.read(externalUrlOpenerProvider)(Uri.parse(url));
    if (!ref.mounted) return;
    if (!opened) {
      state = CheckoutState(
        phase: CheckoutPhase.failed,
        reference: reference,
        problem: CheckoutProblem.overlayUnavailable,
      );
      return;
    }
    await _confirm(reference);
  }

  /// Relit le serveur a la demande, apres une coupure ou une longue attente.
  Future<void> recheck() async {
    final reference = state.reference;
    if (reference == null ||
        _polling ||
        state.phase == CheckoutPhase.preparing) {
      return;
    }
    await _confirm(reference);
  }

  Future<void> dismiss() async {
    if (state.busy) return;
    state = const CheckoutState();
  }

  /// Apres une page fermee sans paiement. [declinedInPage] : la page a
  /// montre un refus, que le client doit retrouver dans Wousson.
  Future<void> _readOnce(
    String reference, {
    bool declinedInPage = false,
  }) async {
    PaymentConfirmation result;
    try {
      result = await _read(reference);
    } on Object {
      if (!ref.mounted) return;
      // Serveur muet. Fermee sans payer : rien n'a ete lance, rien a dire.
      // Apres un refus : on ne sait pas, on le dit.
      state = declinedInPage
          ? CheckoutState(phase: CheckoutPhase.offline, reference: reference)
          : const CheckoutState();
      return;
    }
    if (!ref.mounted) return;
    state = switch (result) {
      PaymentConfirmation.confirmed => CheckoutState(
        phase: CheckoutPhase.confirmed,
        reference: reference,
      ),
      PaymentConfirmation.failed => CheckoutState(
        phase: CheckoutPhase.failed,
        reference: reference,
        problem: CheckoutProblem.declined,
      ),
      PaymentConfirmation.pending when declinedInPage => CheckoutState(
        phase: CheckoutPhase.failed,
        reference: reference,
        problem: CheckoutProblem.notCompleted,
      ),
      PaymentConfirmation.pending => const CheckoutState(),
    };
    switch (result) {
      case PaymentConfirmation.confirmed:
        _refreshAccess();
      case PaymentConfirmation.failed:
        ref.invalidate(subscriptionPaymentsProvider);
      case PaymentConfirmation.pending:
    }
  }

  /// Lit le serveur jusqu'a ce que le webhook soit arrive.
  Future<void> _confirm(String reference) async {
    final delay = ref.read(checkoutPollDelayProvider);
    _polling = true;
    try {
      await _poll(reference, delay);
    } finally {
      _polling = false;
    }
  }

  Future<void> _poll(String reference, Duration delay) async {
    for (var lecture = 0; lecture < _maxReads; lecture++) {
      state = CheckoutState(
        phase: CheckoutPhase.confirming,
        reference: reference,
        waitedLong: lecture >= _longWait,
      );

      final PaymentConfirmation result;
      try {
        result = await _read(reference);
      } on Object {
        if (!ref.mounted) return;
        state = CheckoutState(
          phase: CheckoutPhase.offline,
          reference: reference,
        );
        return;
      }
      if (!ref.mounted) return;

      switch (result) {
        case PaymentConfirmation.confirmed:
          state = CheckoutState(
            phase: CheckoutPhase.confirmed,
            reference: reference,
          );
          _refreshAccess();
          return;
        case PaymentConfirmation.failed:
          state = CheckoutState(
            phase: CheckoutPhase.failed,
            reference: reference,
            problem: CheckoutProblem.declined,
          );
          ref.invalidate(subscriptionPaymentsProvider);
          return;
        case PaymentConfirmation.pending:
          await Future<void>.delayed(delay);
          if (!ref.mounted) return;
      }
    }

    // Toujours en attente : on ne conclut ni au succes ni a l'echec.
    state = CheckoutState(
      phase: CheckoutPhase.confirming,
      reference: reference,
      waitedLong: true,
    );
  }

  Future<PaymentConfirmation> _read(String reference) async {
    final payments = await ref.read(billingRepositoryProvider).payments();
    return confirmationOf(payments, reference);
  }

  void _refreshAccess() {
    ref
      ..invalidate(subscriptionStateProvider)
      ..invalidate(subscriptionPaymentsProvider);
  }
}
