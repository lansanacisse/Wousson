import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/app/providers.dart';
import 'package:wousson/app/theme/wousson_theme.dart';
import 'package:wousson/core/identity/user_context.dart';
import 'package:wousson/core/permissions/roles.dart';
import 'package:wousson/features/billing/presentation/entry_lock.dart';
import 'package:wousson/features/finance/data/finance_repository.dart';
import 'package:wousson/features/finance/domain/finance.dart';
import 'package:wousson/features/finance/domain/period_closure.dart';
import 'package:wousson/features/finance/presentation/sales_screen.dart';
import 'package:wousson/l10n/generated/app_localizations.dart';

/// Les gestes d'une vente dependent de son statut.
void main() {
  Future<void> openMenu(WidgetTester tester, FinancialStatus status) async {
    tester.view.physicalSize = const Size(420, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          financeRepositoryProvider.overrideWithValue(
            _FakeFinance(
              Sale(
                id: 's',
                organizationId: 'org',
                farmId: 'farm-1',
                type: SaleType.eggs,
                quantity: 2,
                unit: 'alveole',
                unitPrice: 5,
                currency: 'EUR',
                occurredOn: DateTime.now(),
                operationId: 'op',
                status: status,
              ),
            ),
          ),
          entryLockedProvider.overrideWithValue(false),
          currentFarmIdProvider.overrideWith(_StubFarm.new),
          userContextProvider.overrideWith(
            (ref) async => const UserContext(
              userId: 'u',
              isPlatformAdmin: false,
              organizationId: 'org',
              organizationName: 'Ferme test',
              role: OrgRole.farmOperator,
              duties: <MemberDuty>{...MemberDuty.values},
              status: MemberStatus.active,
              farmIds: <String>{'farm-1'},
            ),
          ),
        ],
        child: MaterialApp(
          locale: const Locale('fr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: WoussonTheme.light,
          home: const SalesScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
  }

  testWidgets('une vente annulée se rétablit, elle ne se corrige pas', (
    tester,
  ) async {
    await openMenu(tester, FinancialStatus.cancelled);
    expect(find.text('Corriger'), findsNothing);
    expect(find.text('Rétablir'), findsOneWidget);
  });

  testWidgets('une vente confirmée se corrige et s’annule', (tester) async {
    await openMenu(tester, FinancialStatus.confirmed);
    expect(find.text('Corriger'), findsOneWidget);
    expect(find.text('Annuler la vente'), findsOneWidget);
    expect(find.text('Rétablir'), findsNothing);
  });
}

class _StubFarm extends CurrentFarm {
  @override
  String? build() => 'farm-1';
}

class _FakeFinance implements FinanceRepository {
  _FakeFinance(this.sale);

  final Sale sale;

  @override
  Future<List<Sale>> sales(
    String farmId, {
    int limit = 100,
    DateTime? month,
    DateTime? from,
    DateTime? to,
  }) async => <Sale>[sale];

  @override
  Future<ClosureCalendar> closures(String farmId) async => ClosureCalendar.open;

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      Future<dynamic>.value(const <dynamic>[]);
}
