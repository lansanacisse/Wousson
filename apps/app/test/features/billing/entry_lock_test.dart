import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/app/providers.dart';
import 'package:wousson/core/permissions/access_control.dart';
import 'package:wousson/core/permissions/access_scope.dart';
import 'package:wousson/core/permissions/roles.dart';
import 'package:wousson/features/billing/domain/billing.dart';
import 'package:wousson/features/billing/presentation/billing_providers.dart';
import 'package:wousson/features/billing/presentation/entry_lock.dart';
import 'package:wousson/l10n/generated/app_localizations.dart';

/// Pendant le verrou, le formulaire ne s'ouvre pas : on le dit avant.
void main() {
  late int ouverts;

  Future<void> pump(
    WidgetTester tester, {
    required SubscriptionState? state,
    OrgRole role = OrgRole.farmOperator,
  }) async {
    ouverts = 0;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          subscriptionStateProvider.overrideWith((ref) async => state),
          accessProvider.overrideWithValue(
            AccessControl(
              AccessScope(
                userId: 'u',
                organizationId: 'org',
                role: role,
                status: MemberStatus.active,
                farmIds: const <String>{'farm'},
              ),
            ),
          ),
        ],
        child: MaterialApp(
          locale: const Locale('fr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Consumer(
              builder: (context, ref, _) {
                // Le bandeau lit l'abonnement dans la coquille ; ici, ce
                // widget en tient lieu.
                ref.watch(subscriptionStateProvider);
                return TextButton(
                  onPressed: () {
                    if (!entryAllowed(context)) return;
                    ouverts++;
                  },
                  child: const Text('Collecte'),
                );
              },
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('saisie ouverte : le formulaire s’ouvre', (tester) async {
    await pump(
      tester,
      state: SubscriptionState(
        status: 'active',
        currentPeriodEnd: DateTime.now().add(const Duration(days: 20)),
      ),
    );
    await tester.tap(find.text('Collecte'));
    await tester.pumpAndSettle();

    expect(ouverts, 1);
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('sans abonnement, rien ne se bloque', (tester) async {
    await pump(tester, state: null);
    await tester.tap(find.text('Collecte'));
    await tester.pumpAndSettle();

    expect(ouverts, 1);
  });

  testWidgets('verrou : le gestionnaire apprend pourquoi, rien ne s’ouvre', (
    tester,
  ) async {
    await pump(
      tester,
      state: SubscriptionState(
        status: 'cancelled',
        cancelledAt: DateTime.now().subtract(const Duration(days: 1)),
      ),
    );
    await tester.tap(find.text('Collecte'));
    await tester.pumpAndSettle();

    expect(ouverts, 0);
    expect(find.text('Saisie suspendue'), findsOneWidget);
    expect(find.textContaining('responsable de votre organisation'), findsOne);
    expect(find.text('Voir l’abonnement'), findsNothing);
  });

  testWidgets('verrou : le responsable se voit proposer l’abonnement', (
    tester,
  ) async {
    await pump(
      tester,
      role: OrgRole.farmManager,
      state: SubscriptionState(
        status: 'trialing',
        currentPeriodEnd: DateTime.now().subtract(const Duration(hours: 1)),
      ),
    );
    await tester.tap(find.text('Collecte'));
    await tester.pumpAndSettle();

    expect(ouverts, 0);
    expect(find.textContaining('réglez l’abonnement'), findsOneWidget);
  });

  testWidgets('accès offert : jamais de verrou', (tester) async {
    await pump(
      tester,
      state: SubscriptionState.exempted(
        SubscriptionState(
          status: 'trialing',
          currentPeriodEnd: DateTime.now().subtract(const Duration(days: 9)),
        ),
      ),
    );
    await tester.tap(find.text('Collecte'));
    await tester.pumpAndSettle();

    expect(ouverts, 1);
  });
}
