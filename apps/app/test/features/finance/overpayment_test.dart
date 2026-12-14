import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/app/providers.dart';
import 'package:wousson/app/theme/wousson_theme.dart';
import 'package:wousson/features/finance/data/finance_repository.dart';
import 'package:wousson/features/finance/domain/finance.dart';
import 'package:wousson/features/finance/presentation/payment_sheet.dart';
import 'package:wousson/features/finance/presentation/sale_sheet.dart';
import 'package:wousson/l10n/generated/app_localizations.dart';

/// Un reglement superieur au du se dit avant l'envoi. L'ecran annoncait
/// « La vente sera entièrement réglée », puis le serveur refusait.
void main() {
  Future<void> pump(WidgetTester tester, Widget sheet) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          financeRepositoryProvider.overrideWithValue(_FakeFinance()),
        ],
        child: MaterialApp(
          locale: const Locale('fr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: WoussonTheme.light,
          home: Scaffold(body: sheet),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder field(String label) => find.byWidgetPredicate(
    (w) => w is TextField && (w.decoration?.labelText ?? '').startsWith(label),
  );

  VoidCallback? button(WidgetTester tester, String label) => tester
      .widget<FilledButton>(find.widgetWithText(FilledButton, label))
      .onPressed;

  testWidgets('encaisser plus que le reste dû est refusé et dit pourquoi', (
    tester,
  ) async {
    final day = DateTime(2026, 12, 12);
    await pump(
      tester,
      PaymentSheet(
        farmId: 'farm-1',
        sale: Sale(
          id: 's',
          organizationId: 'org',
          farmId: 'farm-1',
          type: SaleType.eggs,
          quantity: 2,
          unit: 'alveole',
          unitPrice: 50,
          currency: 'EUR',
          occurredOn: day,
          operationId: 'op',
          status: FinancialStatus.confirmed,
        ),
        balance: SaleBalance(
          saleId: 's',
          totalAmount: 100,
          paidAmount: 70,
          currency: 'EUR',
          occurredOn: day,
        ),
      ),
    );
    expect(find.text('La vente sera entièrement réglée.'), findsOneWidget);

    final amount = find.byType(TextField).first;
    await tester.enterText(amount, '30,01');
    await tester.pumpAndSettle();
    expect(find.textContaining('dépasse le reste dû'), findsOneWidget);
    expect(find.text('La vente sera entièrement réglée.'), findsNothing);
    expect(button(tester, 'Enregistrer le règlement'), isNull);

    await tester.enterText(amount, '30');
    await tester.pumpAndSettle();
    expect(find.textContaining('dépasse le reste dû'), findsNothing);
    expect(button(tester, 'Enregistrer le règlement'), isNotNull);
  });

  testWidgets('une vente réglée au-delà de son total ne part pas', (
    tester,
  ) async {
    await pump(tester, const SaleSheet(farmId: 'farm-1'));
    await tester.enterText(field('Nombre d’alvéoles'), '2');
    await tester.enterText(field('Prix unitaire'), '5');
    await tester.enterText(field('Montant déjà réglé'), '12');
    await tester.pumpAndSettle();

    expect(find.textContaining('dépasse le total de la vente'), findsOneWidget);
    expect(find.text('Vente entièrement réglée.'), findsNothing);
    expect(button(tester, 'Enregistrer la vente'), isNull);
  });

  test('au centime près : un reste de calcul ne bloque pas', () {
    expect(overpays(0.1 + 0.2, 0.3), isFalse);
    expect(overpays(0.31, 0.3), isTrue);
  });
}

class _FakeFinance implements FinanceRepository {
  @override
  Future<int> eggStock(String farmId, DateTime day) async => 900;

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      Future<dynamic>.value(const <dynamic>[]);
}
