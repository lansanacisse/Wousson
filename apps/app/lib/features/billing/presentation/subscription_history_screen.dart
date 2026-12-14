import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../app/theme/wousson_theme.dart';
import '../../../core/errors/user_message.dart';
import '../../../core/i18n/l10n.dart';
import '../../../shared/widgets/wousson_badge.dart';
import '../../../shared/widgets/wousson_card.dart';
import '../../../shared/widgets/wousson_empty_state.dart';
import '../../../shared/widgets/wousson_error_state.dart';
import '../../../shared/widgets/wousson_loader.dart';
import '../../insights/presentation/metric_widgets.dart' show formatAmount;
import '../domain/billing.dart';
import 'billing_providers.dart';
import 'subscription_status_card.dart';

/// Les règlements de l'abonnement, du plus récent au plus ancien.
class SubscriptionHistoryScreen extends ConsumerWidget {
  const SubscriptionHistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final paiements = ref.watch(subscriptionPaymentsProvider);

    if (paiements.isLoading && !paiements.hasValue) {
      return WoussonLoader(message: context.l10n.billLoading);
    }
    if (paiements.hasError && !paiements.hasValue) {
      return WoussonErrorState(
        title: context.l10n.billUnavailableTitle,
        description: context.l10n.billUnavailableDescription,
        details: '${paiements.error}',
        onRetry: () => ref.invalidate(subscriptionPaymentsProvider),
      );
    }

    // SEULS LES REGLEMENTS ABOUTIS OU REFUSES : une intention en attente est
    // interne, elle ne se montre pas.
    final liste = (paiements.value ?? <SubscriptionPayment>[])
        .where((p) => p.isSettledOrDeclined)
        .toList(growable: false);

    return RefreshIndicator(
      onRefresh: () => ref.refresh(subscriptionPaymentsProvider.future),
      child: ListView(
        padding: const EdgeInsets.all(WoussonSpacing.lg),
        children: <Widget>[
          if (liste.isEmpty)
            WoussonEmptyState(
              icon: Icons.receipt_long_outlined,
              title: context.l10n.billHistoryEmptyTitle,
              description: context.l10n.billHistoryEmptyBody,
            )
          else
            for (final paiement in liste)
              Padding(
                padding: const EdgeInsets.only(bottom: WoussonSpacing.sm),
                child: _Reglement(paiement: paiement),
              ),
        ],
      ),
    );
  }
}

class _Reglement extends ConsumerStatefulWidget {
  const _Reglement({required this.paiement});

  final SubscriptionPayment paiement;

  @override
  ConsumerState<_Reglement> createState() => _ReglementState();
}

class _ReglementState extends ConsumerState<_Reglement> {
  bool _enCours = false;

  Future<void> _ouvrirFacture() async {
    setState(() => _enCours = true);
    try {
      final url = await ref
          .read(billingRepositoryProvider)
          .invoiceUrl(widget.paiement.id);
      // `_self` : apres une attente, un navigateur bloque toute nouvelle
      // fenetre. Le lien est un telechargement, la page reste en place.
      await launchUrl(
        url,
        mode: LaunchMode.externalApplication,
        webOnlyWindowName: '_self',
      );
    } on Object catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            describeFailure(
              error,
              action: context.l10n.billInvoiceFailedAction,
            ).message,
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _enCours = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final paiement = widget.paiement;
    return WoussonCard(
      title: context.l10n.billAmountExclTax(
        formatAmount(paiement.amount, paiement.currency),
      ),
      subtitle: context.l10n.billPaymentLine(
        formatDay(paiement.createdAt),
        paiement.billingInterval == 'year'
            ? context.l10n.billFormulaYearly
            : context.l10n.billFormulaMonthly,
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (paiement.hasInvoice) ...<Widget>[
            TextButton.icon(
              icon: const Icon(Icons.receipt_long_outlined),
              label: Text(context.l10n.billInvoice),
              onPressed: _enCours ? null : _ouvrirFacture,
            ),
            const SizedBox(width: WoussonSpacing.sm),
          ],
          WoussonBadge(
            label: paiement.status.labelIn(context.l10n),
            tone: paiement.status == PaymentStatus.succeeded
                ? WoussonBadgeTone.positive
                : paiement.status == PaymentStatus.refunded
                ? WoussonBadgeTone.neutral
                : WoussonBadgeTone.critical,
          ),
        ],
      ),
      child: const SizedBox.shrink(),
    );
  }
}
