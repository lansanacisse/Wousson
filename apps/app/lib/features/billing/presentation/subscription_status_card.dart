import 'package:flutter/material.dart';

import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../core/i18n/l10n.dart';
import '../../../shared/widgets/wousson_badge.dart';
import '../../../shared/widgets/wousson_card.dart';
import '../../../shared/widgets/wousson_notification.dart';
import '../domain/billing.dart';

/// État de l'abonnement et date de validité, tels que le serveur les donne.
class SubscriptionStatusCard extends StatelessWidget {
  const SubscriptionStatusCard({super.key, required this.state});

  final SubscriptionState? state;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    // AUCUN ABONNEMENT N'EST PAS UN IMPAYE. Une organisation qui n'a jamais
    // rien souscrit ecrit normalement : le dire evite qu'elle croie devoir
    // payer pour continuer.
    if (state == null) {
      return WoussonCard(
        title: context.l10n.billNoneTitle,
        child: Text(context.l10n.billNoneDescription),
      );
    }

    final etat = state!;
    if (etat.exempt) {
      return WoussonCard(
        title: context.l10n.billExemptTitle,
        child: Text(context.l10n.billExemptBody),
      );
    }
    final grace = etat.graceEnd;
    return WoussonCard(
      title: etat.planName ?? context.l10n.billSubscription,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          WoussonBadge(
            label: etat.isLocked
                ? context.l10n.billEntrySuspended
                : grace != null
                ? context.l10n.billPastDue
                : etat.isTrial
                ? context.l10n.billTrial
                : context.l10n.billActive,
            tone: etat.isLocked
                ? WoussonBadgeTone.critical
                : grace != null || etat.isTrial
                ? WoussonBadgeTone.pending
                : WoussonBadgeTone.positive,
          ),
          if (grace != null) ...<Widget>[
            const SizedBox(height: WoussonSpacing.sm),
            WoussonNotification(
              message: context.l10n.billGraceUntil(formatDay(grace)),
            ),
          ] else if (_echeance(context, etat)
              case final String echeance) ...<Widget>[
            const SizedBox(height: WoussonSpacing.sm),
            Text(echeance, style: theme.textTheme.bodyMedium),
          ],
          if (etat.cancelAtPeriodEnd && !etat.isLocked) ...<Widget>[
            const SizedBox(height: WoussonSpacing.sm),
            WoussonNotification(message: context.l10n.billNoRenewal),
          ],
          if (etat.isLocked) ...<Widget>[
            const SizedBox(height: WoussonSpacing.sm),
            Text(
              context.l10n.billDataReadable,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: WoussonColors.textMuted,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// La date qui accompagne le badge. Suspendu, elle est passée : la
/// résiliation, ou l'échéance dépassée ; sans date passée connue, rien.
String? _echeance(BuildContext context, SubscriptionState etat) {
  final l = context.l10n;
  if (etat.isLocked) {
    if (etat.cancelledOn case final DateTime jour) {
      return l.billCancelledOn(formatDay(jour));
    }
    if (etat.periodEndedOn case final DateTime jour) {
      return l.billPeriodEnded(formatDay(jour));
    }
    return null;
  }
  final fin = etat.currentPeriodEnd;
  if (fin == null) return null;
  if (etat.paidFrom case final DateTime debut) {
    return l.billTrialThenPaid(formatDay(debut), formatDay(fin));
  }
  return etat.isTrial
      ? l.billTrialUntil(formatDay(fin))
      : l.billValidUntil(formatDay(fin));
}

String formatDay(DateTime date) =>
    '${date.day.toString().padLeft(2, '0')}/'
    '${date.month.toString().padLeft(2, '0')}/${date.year}';
