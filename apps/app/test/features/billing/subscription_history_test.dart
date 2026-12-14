import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as supabase;
import 'package:wousson/app/theme/wousson_theme.dart';
import 'package:wousson/features/billing/data/billing_repository.dart';
import 'package:wousson/features/billing/domain/billing.dart';
import 'package:wousson/features/billing/presentation/billing_providers.dart';
import 'package:wousson/features/billing/presentation/subscription_history_screen.dart';
import 'package:wousson/l10n/generated/app_localizations.dart';

/// La facture d'un reglement se demande au serveur au moment de l'ouvrir.
class _FakeBilling implements BillingRepository {
  _FakeBilling(this.rows);

  final List<SubscriptionPayment> rows;
  final List<String> asked = <String>[];

  @override
  Future<List<SubscriptionPayment>> payments({int limit = 20}) async => rows;

  @override
  Future<Uri> invoiceUrl(String paymentId) async {
    asked.add(paymentId);
    throw const supabase.FunctionException(
      status: 404,
      details: <String, String>{'error': 'Ce règlement n’a pas de facture.'},
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

SubscriptionPayment _payment(
  String id,
  PaymentStatus status, {
  String? providerPaymentId,
}) => SubscriptionPayment(
  id: id,
  reference: 'WSN-$id',
  provider: 'paddle',
  status: status,
  amount: 22,
  currency: 'EUR',
  createdAt: DateTime(2026, 12, 13),
  expiresAt: DateTime(2027, 12, 13),
  billingInterval: 'month',
  providerPaymentId: providerPaymentId,
);

void main() {
  Future<_FakeBilling> pump(
    WidgetTester tester,
    List<SubscriptionPayment> rows,
  ) async {
    final repository = _FakeBilling(rows);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [billingRepositoryProvider.overrideWithValue(repository)],
        child: MaterialApp(
          locale: const Locale('fr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: WoussonTheme.light,
          home: const Scaffold(body: SubscriptionHistoryScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return repository;
  }

  testWidgets('la facture s’offre sur ce que le fournisseur a encaissé', (
    tester,
  ) async {
    await pump(tester, <SubscriptionPayment>[
      _payment('1', PaymentStatus.succeeded, providerPaymentId: 'txn_1'),
      _payment('2', PaymentStatus.refunded, providerPaymentId: 'txn_2'),
      // Refuse : rien n'a ete encaisse. Regle a la main : aucun fournisseur.
      _payment('3', PaymentStatus.failed, providerPaymentId: 'txn_3'),
      _payment('4', PaymentStatus.succeeded),
    ]);

    expect(find.text('Facture'), findsNWidgets(2));
  });

  testWidgets('une facture indisponible se dit', (tester) async {
    final repository = await pump(tester, <SubscriptionPayment>[
      _payment('1', PaymentStatus.succeeded, providerPaymentId: 'txn_1'),
    ]);

    await tester.tap(find.text('Facture'));
    await tester.pumpAndSettle();

    expect(repository.asked, <String>['1']);
    expect(find.text('Ce règlement n’a pas de facture.'), findsOneWidget);
  });
}
