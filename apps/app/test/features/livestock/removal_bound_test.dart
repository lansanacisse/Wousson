import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/app/theme/wousson_theme.dart';
import 'package:wousson/features/livestock/domain/farm_population.dart';
import 'package:wousson/features/livestock/domain/livestock_category.dart';
import 'package:wousson/features/livestock/domain/livestock_event.dart';
import 'package:wousson/features/livestock/presentation/laying_start_sheet.dart';
import 'package:wousson/features/livestock/presentation/livestock_providers.dart';
import 'package:wousson/features/livestock/presentation/mortality_sheet.dart';
import 'package:wousson/l10n/generated/app_localizations.dart';
import 'package:wousson/shared/widgets/wousson_button.dart';

/// Une saisie qui retire plus de betes qu'il n'y en a a sa date est
/// refusee : elle reste telle que tapee, le champ le dit, rien ne part.
void main() {
  final today = productionDay(DateTime.now());

  Future<List<RemovableKey>> pump(
    WidgetTester tester,
    Widget sheet, {
    required int Function(RemovableKey key) removable,
  }) async {
    final asked = <RemovableKey>[];
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          farmPopulationProvider.overrideWith(
            (ref, farmId) async => FarmPopulation(
              farmId: farmId,
              layers: 800,
              chicks: 450,
              hasLayerHistory: true,
              hasChickHistory: true,
            ),
          ),
          mortalityCausesProvider.overrideWith((ref) async => const <String>[]),
          removableCountProvider.overrideWith((ref, key) async {
            asked.add(key);
            return removable(key);
          }),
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
    return asked;
  }

  VoidCallback? save(WidgetTester tester) =>
      tester.widget<WoussonButton>(find.byType(WoussonButton)).onPressed;

  Future<void> type(WidgetTester tester, String text) async {
    await tester.enterText(find.byType(TextField), text);
    await tester.pumpAndSettle();
  }

  /// Un jour passe, choisi dans le calendrier : le 1er du mois, ou celui
  /// du mois precedent si l'on est le 1er.
  Future<DateTime> pickPastDay(WidgetTester tester, String label) async {
    await tester.tap(find.text(label));
    await tester.pumpAndSettle();
    var day = DateTime(today.year, today.month);
    if (today.day == 1) {
      await tester.tap(find.byIcon(Icons.chevron_left));
      await tester.pumpAndSettle();
      day = DateTime(today.year, today.month - 1);
    }
    await tester.tap(
      find.descendant(of: find.byType(Dialog), matching: find.text('1')),
    );
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    return day;
  }

  group('La mortalité', () {
    testWidgets('au-delà de l’effectif : la saisie reste, refusée et dite', (
      tester,
    ) async {
      final asked = await pump(
        tester,
        const MortalitySheet(farmId: 'f'),
        removable: (_) => 800,
      );

      expect(asked.last, (
        farmId: 'f',
        category: LivestockCategory.layer,
        day: today,
      ));

      await type(tester, '900');

      expect(find.widgetWithText(TextField, '900'), findsOneWidget);
      expect(
        find.text(
          '900 dépasse l’effectif disponible à cette date : '
          '800 pondeuses.',
        ),
        findsOneWidget,
      );
      expect(save(tester), isNull);

      await type(tester, '800');

      expect(find.textContaining('dépasse'), findsNothing);
      expect(save(tester), isNotNull);
    });

    testWidgets('zéro n’est pas une déclaration', (tester) async {
      await pump(
        tester,
        const MortalitySheet(farmId: 'f'),
        removable: (_) => 800,
      );

      await type(tester, '0');

      expect(find.widgetWithText(TextField, '0'), findsOneWidget);
      expect(save(tester), isNull);
    });

    testWidgets('la borne est l’effectif du jour choisi, pas d’aujourd’hui', (
      tester,
    ) async {
      final asked = await pump(
        tester,
        const MortalitySheet(farmId: 'f'),
        removable: (key) => key.day == today ? 800 : 120,
      );

      await type(tester, '200');
      expect(save(tester), isNotNull);

      final day = await pickPastDay(tester, 'Jour de la mortalité');

      expect(asked.last.day, day);
      expect(
        find.text(
          '200 dépasse l’effectif disponible à cette date : '
          '120 pondeuses.',
        ),
        findsOneWidget,
      );
      expect(find.widgetWithText(TextField, '200'), findsOneWidget);
      expect(save(tester), isNull);
    });

    testWidgets('la borne suit la catégorie', (tester) async {
      final asked = await pump(
        tester,
        const MortalitySheet(farmId: 'f'),
        removable: (key) => key.category == LivestockCategory.chick ? 450 : 800,
      );

      await tester.tap(find.widgetWithText(ChoiceChip, 'Poussins'));
      await tester.pumpAndSettle();
      await type(tester, '500');

      expect(asked.last.category, LivestockCategory.chick);
      expect(
        find.text(
          '500 dépasse l’effectif disponible à cette date : '
          '450 poussins.',
        ),
        findsOneWidget,
      );
      expect(save(tester), isNull);
    });
  });

  group('La mise en ponte', () {
    testWidgets('au-delà des poussins disponibles : refusée et dite', (
      tester,
    ) async {
      final asked = await pump(
        tester,
        const LayingStartSheet(farmId: 'f'),
        removable: (_) => 450,
      );

      expect(asked.last.category, LivestockCategory.chick);
      // Rien n'est propose : un appui trop vite passait toute la bande.
      expect(find.widgetWithText(TextField, '0'), findsOneWidget);
      expect(save(tester), isNull);

      await type(tester, '450');
      expect(save(tester), isNotNull);

      await type(tester, '600');

      expect(find.widgetWithText(TextField, '600'), findsOneWidget);
      expect(
        find.text(
          '600 dépasse l’effectif disponible à cette date : '
          '450 poussins.',
        ),
        findsOneWidget,
      );
      expect(save(tester), isNull);
    });

    testWidgets('la borne est celle du jour choisi', (tester) async {
      final asked = await pump(
        tester,
        const LayingStartSheet(farmId: 'f'),
        removable: (key) => key.day == today ? 450 : 100,
      );

      await type(tester, '300');
      expect(save(tester), isNotNull);

      final day = await pickPastDay(tester, 'Jour de la mise en ponte');

      expect(asked.last.day, day);
      expect(find.widgetWithText(TextField, '300'), findsOneWidget);
      expect(
        find.text(
          '300 dépasse l’effectif disponible à cette date : '
          '100 poussins.',
        ),
        findsOneWidget,
      );
      expect(save(tester), isNull);
    });
  });
}
