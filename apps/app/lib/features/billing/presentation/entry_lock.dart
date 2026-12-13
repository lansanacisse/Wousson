import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/providers.dart';
import '../../../core/i18n/l10n.dart';
import '../../../core/permissions/permissions.dart';
import 'billing_providers.dart';

/// La saisie est-elle suspendue pour l'organisation courante ?
///
/// POUR L'AFFICHAGE SEULEMENT : c'est `app.require_active_subscription` qui
/// refuse l'écriture. Tant que l'abonnement se lit, ou s'il ne se lit pas,
/// la réponse est non : on n'invente pas un verrou, le serveur tranchera.
final entryLockedProvider = Provider<bool>((ref) {
  if (!ref.watch(accessProvider).scope.isActiveMember) return false;
  return ref.watch(subscriptionStateProvider).value?.isLocked ?? false;
});

/// À appeler avant d'ouvrir un formulaire de saisie.
///
/// Vrai si la saisie est ouverte. Sinon une boîte de dialogue dit pourquoi,
/// propose l'abonnement à qui peut le régler, et le formulaire ne s'ouvre
/// pas : on n'apprend plus le verrou au moment d'enregistrer. Une boîte et
/// non un message en bas d'écran, parce que certains gestes partent d'une
/// feuille, qui le recouvrirait.
bool entryAllowed(BuildContext context) {
  final container = ProviderScope.containerOf(context, listen: false);
  if (!container.read(entryLockedProvider)) return true;

  final canPay = container.read(accessProvider).can(Permissions.billingPay);
  final router = GoRouter.maybeOf(context);
  showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(context.l10n.billEntrySuspended),
      content: Text(
        canPay
            ? context.l10n.entryLockedPay
            : context.l10n.entryLockedTellManager,
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(context.l10n.commonClose),
        ),
        if (canPay && router != null)
          FilledButton(
            onPressed: () {
              Navigator.of(context).pop();
              router.go(kSubscriptionLocation);
            },
            child: Text(context.l10n.subBannerSeeSubscription),
          ),
      ],
    ),
  );
  return false;
}
