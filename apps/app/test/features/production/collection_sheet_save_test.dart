import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/app/theme/wousson_theme.dart';
import 'package:wousson/features/finance/domain/period_closure.dart';
import 'package:wousson/features/finance/presentation/finance_providers.dart';
import 'package:wousson/features/production/presentation/collection_providers.dart';
import 'package:wousson/features/production/presentation/collection_sheet.dart';
import 'package:wousson/l10n/generated/app_localizations.dart';

/// Dans une fenetre basse, « Enregistrer » reste entier sous le curseur.
/// Le taux de ponte, affiche apres la frappe, le poussait hors de l'ecran :
/// il fallait plusieurs clics pour l'atteindre.
void main() {
  for (final height in <double>[600, 420]) {
    testWidgets('fenêtre de $height : le bouton ne bouge pas', (tester) async {
      tester.view.physicalSize = Size(1280, height);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            closureCalendarProvider.overrideWith(
              (ref, farmId) => ClosureCalendar.open,
            ),
            collectionOnDayProvider.overrideWith((ref, key) async => null),
            layersOnDayProvider.overrideWith((ref, key) async => 315),
          ],
          child: MaterialApp(
            locale: const Locale('fr'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: WoussonTheme.light,
            home: const Scaffold(
              body: Align(
                alignment: Alignment.bottomCenter,
                child: CollectionSheet(farmId: 'f'),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final button = find.widgetWithText(FilledButton, 'Enregistrer');
      final before = tester.getRect(button);
      await tester.enterText(find.byType(TextField).first, '8');
      await tester.pumpAndSettle();

      expect(find.textContaining('Taux de ponte'), findsOneWidget);
      expect(tester.getRect(button), before);
      expect(before.bottom, lessThanOrEqualTo(height));
      expect(button.hitTestable(), findsOneWidget);
    });
  }
}
