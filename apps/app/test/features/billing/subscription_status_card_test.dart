import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/features/billing/domain/billing.dart';
import 'package:wousson/features/billing/presentation/subscription_status_card.dart';
import 'package:wousson/l10n/generated/app_localizations.dart';

/// L'essai se dit comme tel : « Actif » le ferait passer pour réglé.
void main() {
  Future<void> pump(WidgetTester tester, SubscriptionState state) =>
      tester.pumpWidget(
        MaterialApp(
          locale: const Locale('fr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(body: SubscriptionStatusCard(state: state)),
        ),
      );

  final later = DateTime.now().add(const Duration(days: 14));

  testWidgets('pendant l’essai, le badge dit « Essai »', (tester) async {
    await pump(
      tester,
      SubscriptionState(status: 'trialing', currentPeriodEnd: later),
    );

    expect(find.text('Essai'), findsOneWidget);
    expect(find.text('Actif'), findsNothing);
    expect(find.textContaining('Essai jusqu’au'), findsOneWidget);
  });

  testWidgets('un abonnement réglé reste « Actif »', (tester) async {
    await pump(
      tester,
      SubscriptionState(status: 'active', currentPeriodEnd: later),
    );

    expect(find.text('Actif'), findsOneWidget);
    expect(find.text('Essai'), findsNothing);
  });

  testWidgets(
    'payé pendant l’essai : l’essai puis la période payée, accès ouvert',
    (tester) async {
      final debut = DateTime.now().add(const Duration(days: 10));
      final fin = DateTime.now().add(const Duration(days: 41));
      final etat = SubscriptionState(
        status: 'active',
        currentPeriodStart: debut,
        currentPeriodEnd: fin,
        managedByProvider: true,
      );
      await pump(tester, etat);

      expect(etat.paidFrom, debut);
      expect(etat.isLocked, isFalse);
      expect(
        find.text(
          'Essai jusqu’au ${formatDay(debut)}, '
          'puis abonnement payé jusqu’au ${formatDay(fin)}',
        ),
        findsOneWidget,
      );
      expect(find.text('Saisie suspendue'), findsNothing);
    },
  );

  testWidgets('une période payée déjà commencée se dit « Valable jusqu’au »', (
    tester,
  ) async {
    final etat = SubscriptionState(
      status: 'active',
      currentPeriodStart: DateTime.now().subtract(const Duration(days: 3)),
      currentPeriodEnd: later,
    );
    await pump(tester, etat);

    expect(etat.paidFrom, isNull);
    expect(find.textContaining('Valable jusqu’au'), findsOneWidget);
  });

  testWidgets('résilié : la date de résiliation, jamais l’échéance future', (
    tester,
  ) async {
    final resiliation = DateTime.now().subtract(const Duration(hours: 1));
    final echeance = DateTime.now().add(const Duration(days: 31));
    await pump(
      tester,
      SubscriptionState(
        status: 'cancelled',
        currentPeriodEnd: echeance,
        cancelledAt: resiliation,
        managedByProvider: true,
      ),
    );

    expect(find.text('Saisie suspendue'), findsOneWidget);
    expect(
      find.text('Abonnement résilié le ${formatDay(resiliation)}'),
      findsOneWidget,
    );
    expect(find.textContaining(formatDay(echeance)), findsNothing);
    expect(find.textContaining('Période terminée'), findsNothing);
  });

  testWidgets('expiré avec une échéance future : aucune date', (tester) async {
    final echeance = DateTime.now().add(const Duration(days: 5));
    await pump(
      tester,
      SubscriptionState(status: 'expired', currentPeriodEnd: echeance),
    );

    expect(find.text('Saisie suspendue'), findsOneWidget);
    expect(find.textContaining(formatDay(echeance)), findsNothing);
  });
}
