import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/app/providers.dart';
import 'package:wousson/app/theme/wousson_theme.dart';
import 'package:wousson/core/permissions/access_control.dart';
import 'package:wousson/features/contacts/domain/contact.dart';
import 'package:wousson/features/contacts/presentation/contacts_providers.dart';
import 'package:wousson/features/finance/domain/finance.dart';
import 'package:wousson/features/finance/presentation/restore_sale_dialog.dart';
import 'package:wousson/l10n/generated/app_localizations.dart';

/// Rétablir se confirme, et demande la fiche client qui manque (ADR-059).
void main() {
  const awa = Contact(
    id: 'awa',
    organizationId: 'org',
    name: 'Awa Condé',
    isCustomer: true,
    isSupplier: false,
  );

  Sale sale({String? contactId}) => Sale(
    id: 's',
    organizationId: 'org',
    farmId: 'farm-1',
    type: SaleType.eggs,
    quantity: 2,
    unit: 'alveole',
    unitPrice: 5,
    currency: 'EUR',
    occurredOn: DateTime(2026, 12, 12),
    operationId: 'op',
    status: FinancialStatus.cancelled,
    contactId: contactId,
  );

  ({Contact? contact})? answer;

  Future<void> open(WidgetTester tester, Sale sale) async {
    answer = null;
    tester.view.physicalSize = const Size(419, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          contactsProvider.overrideWith((ref) async => <Contact>[awa]),
          accessProvider.overrideWithValue(const AccessControl.signedOut()),
        ],
        child: MaterialApp(
          locale: const Locale('fr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: WoussonTheme.light,
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () async =>
                  answer = await showRestoreSaleDialog(context, sale),
              child: const Text('ouvrir'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('ouvrir'));
    await tester.pumpAndSettle();
  }

  FilledButton restoreButton(WidgetTester tester) =>
      tester.widget<FilledButton>(find.byType(FilledButton));

  testWidgets('sans fiche, Rétablir attend le choix du client', (tester) async {
    await open(tester, sale());
    expect(restoreButton(tester).onPressed, isNull);
    expect(find.textContaining('choisissez ou créez sa fiche'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'awa');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Awa Condé'));
    await tester.pumpAndSettle();

    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();
    expect(answer?.contact?.id, 'awa');
  });

  testWidgets('avec une fiche, une confirmation suffit', (tester) async {
    await open(tester, sale(contactId: 'awa'));
    expect(find.byType(TextField), findsNothing);
    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();
    expect(answer, isNotNull);
    expect(answer!.contact, isNull);
  });

  testWidgets('Revenir ne rétablit rien', (tester) async {
    await open(tester, sale(contactId: 'awa'));
    await tester.tap(find.text('Revenir'));
    await tester.pumpAndSettle();
    expect(answer, isNull);
  });
}
