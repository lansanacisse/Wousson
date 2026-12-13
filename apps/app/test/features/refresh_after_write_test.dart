import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/app/providers.dart';
import 'package:wousson/app/theme/wousson_theme.dart';
import 'package:wousson/core/permissions/access_control.dart';
import 'package:wousson/core/permissions/access_scope.dart';
import 'package:wousson/core/permissions/roles.dart';
import 'package:wousson/features/billing/presentation/entry_lock.dart';
import 'package:wousson/features/finance/domain/finance.dart';
import 'package:wousson/features/finance/domain/period_closure.dart';
import 'package:wousson/features/finance/presentation/finance_providers.dart';
import 'package:wousson/features/insights/domain/period.dart';
import 'package:wousson/features/insights/domain/period_metrics.dart';
import 'package:wousson/features/insights/presentation/insights_providers.dart';
import 'package:wousson/features/inventory/domain/inventory.dart';
import 'package:wousson/features/inventory/presentation/inventory_providers.dart';
import 'package:wousson/features/production/data/collections_repository.dart';
import 'package:wousson/features/production/domain/egg_collection.dart';
import 'package:wousson/features/production/presentation/delete_collection_button.dart';
import 'package:wousson/l10n/generated/app_localizations.dart';

/// Une saisie fait relire tout ce qu'elle change, sans recharger la page.
///
/// Recette du 13 décembre 2026 : après une collecte effacée, Stocks montrait
/// encore l'ancien stock ; après une sortie d'aliment, les Marges l'ancien
/// coût. Les écrans restent montés d'un onglet à l'autre, donc leurs
/// providers gardent leur valeur tant que personne ne les invalide.
void main() {
  const farm = 'farm-1';
  final query = InsightsQuery(farm, PeriodWindow.recent(PeriodGrain.day));

  late int stockReads;
  late int costReads;
  late int financeReads;

  setUp(() => stockReads = costReads = financeReads = 0);

  Future<WidgetRef> pump(
    WidgetTester tester, {
    Widget child = const SizedBox.shrink(),
  }) async {
    late WidgetRef captured;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          stockProvider.overrideWith((ref, farmId) async {
            stockReads++;
            return const <StockLine>[];
          }),
          productionCostProvider.overrideWith((ref, query) async {
            costReads++;
            return const <ProductionCostMetrics>[];
          }),
          financeMetricsProvider.overrideWith((ref, query) async {
            financeReads++;
            return const <FinanceMetrics>[];
          }),
          closureCalendarProvider.overrideWith(
            (ref, farmId) => ClosureCalendar.of(const <PeriodClosure>[]),
          ),
          entryLockedProvider.overrideWithValue(false),
          collectionsRepositoryProvider.overrideWithValue(_FakeCollections()),
          accessProvider.overrideWithValue(
            const AccessControl(
              AccessScope(
                userId: 'u',
                organizationId: 'org',
                role: OrgRole.farmOperator,
                duties: <MemberDuty>{...MemberDuty.values},
                status: MemberStatus.active,
                farmIds: <String>{farm},
              ),
            ),
          ),
        ],
        child: MaterialApp(
          locale: const Locale('fr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: WoussonTheme.light,
          home: Scaffold(
            body: Consumer(
              builder: (_, ref, _) {
                captured = ref;
                // Les écrans Stocks et Marges, restés montés.
                ref
                  ..watch(stockProvider(farm))
                  ..watch(productionCostProvider(query))
                  ..watch(financeMetricsProvider(query));
                return child;
              },
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect((stockReads, costReads, financeReads), (1, 1, 1));
    return captured;
  }

  testWidgets('effacer une collecte relit le stock et le coût', (tester) async {
    await pump(
      tester,
      child: DeleteCollectionButton(
        farmId: farm,
        collection: EggCollection(
          id: 'c',
          organizationId: 'org',
          farmId: farm,
          collectionDate: DateTime(2026, 12, 12),
          operationId: 'op',
          trays: 3,
        ),
      ),
    );

    await tester.tap(find.byType(IconButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Supprimer'));
    await tester.pumpAndSettle();

    expect(stockReads, 2);
    expect(costReads, 2);
  });

  testWidgets('une sortie d’aliment relit le coût des Marges', (tester) async {
    final ref = await pump(tester);
    invalidateStock(ref, farm);
    await tester.pumpAndSettle();
    expect(costReads, 2);
  });

  testWidgets('une vente ou un règlement relit les finances', (tester) async {
    final ref = await pump(tester);
    invalidateSales(ref, farm);
    await tester.pumpAndSettle();
    expect(financeReads, 2);
  });

  test('une vente sans fiche ne se rétablit pas en créance anonyme', () {
    Sale sale({String? contactId, double price = 10}) => Sale(
      id: 's',
      organizationId: 'org',
      farmId: farm,
      type: SaleType.eggs,
      quantity: 1,
      unit: 'alveole',
      unitPrice: price,
      currency: 'EUR',
      occurredOn: DateTime(2026, 12, 12),
      operationId: 'op',
      status: FinancialStatus.cancelled,
      contactId: contactId,
    );
    expect(sale().restoresAsUnnamedCredit, isTrue);
    expect(sale(contactId: 'x').restoresAsUnnamedCredit, isFalse);
    expect(sale(price: 0).restoresAsUnnamedCredit, isFalse);
  });
}

class _FakeCollections implements CollectionsRepository {
  @override
  Future<void> delete(EggCollection collection) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
