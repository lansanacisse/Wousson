import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/app/providers.dart';
import 'package:wousson/app/theme/wousson_theme.dart';
import 'package:wousson/features/finance/domain/period_closure.dart';
import 'package:wousson/features/finance/presentation/finance_providers.dart';
import 'package:wousson/features/production/data/collections_repository.dart';
import 'package:wousson/features/production/domain/egg_collection.dart';
import 'package:wousson/features/production/presentation/correct_collection_sheet.dart';
import 'package:wousson/l10n/generated/app_localizations.dart';

/// Une collecte saisie au mauvais jour change de date.
void main() {
  // Un mois passe : tous ses jours sont au calendrier.
  final now = DateTime.now();
  final month = DateTime(now.year, now.month - 1);
  DateTime day(int d) => DateTime(month.year, month.month, d);

  EggCollection collection(String id, DateTime on, {int trays = 14}) =>
      EggCollection(
        id: id,
        organizationId: 'org',
        farmId: 'f',
        collectionDate: on,
        operationId: 'op-$id',
        trays: trays,
        units: 0,
      );

  Future<_FakeCollections> pump(
    WidgetTester tester, {
    EggCollection? other,
    ClosureCalendar calendar = ClosureCalendar.open,
    Size size = const Size(800, 1400),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repository = _FakeCollections(other);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          collectionsRepositoryProvider.overrideWithValue(repository),
          closureCalendarProvider.overrideWith((ref, farmId) => calendar),
        ],
        child: MaterialApp(
          locale: const Locale('fr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: WoussonTheme.light,
          home: Scaffold(
            body: CorrectCollectionSheet(
              farmId: 'f',
              collection: collection('c', day(12)),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return repository;
  }

  Future<void> moveTo(WidgetTester tester, int d) async {
    await tester.tap(find.text('Jour de la collecte'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(of: find.byType(Dialog), matching: find.text('$d')),
    );
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
  }

  VoidCallback? save(WidgetTester tester) =>
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed;

  testWidgets('fenêtre basse : le bouton reste à l’écran', (tester) async {
    await pump(tester, size: const Size(800, 420));

    final button = find.byType(FilledButton);
    expect(tester.getRect(button).bottom, lessThanOrEqualTo(420));
    expect(button.hitTestable(), findsOneWidget);
  });

  testWidgets('changer le jour seul s’enregistre', (tester) async {
    final repository = await pump(tester);
    expect(save(tester), isNull, reason: 'rien n’a bougé');

    await moveTo(tester, 10);
    expect(find.textContaining('La ration d’aliment'), findsOneWidget);
    await tester.tap(find.byType(FilledButton));
    await tester.pump();

    expect(repository.sent, (trays: 14, day: day(10)));
  });

  testWidgets('corriger le compte seul n’envoie pas de date', (tester) async {
    final repository = await pump(tester);
    await tester.enterText(find.byType(TextField).first, '15');
    await tester.pumpAndSettle();
    await tester.tap(find.byType(FilledButton));
    await tester.pump();

    expect(repository.sent, (trays: 15, day: null));
  });

  testWidgets('un jour déjà compté est refusé avant l’envoi', (tester) async {
    await pump(tester, other: collection('d', day(10), trays: 20));
    await moveTo(tester, 10);

    expect(find.textContaining('600'), findsOneWidget);
    expect(save(tester), isNull);
  });

  testWidgets('un mois clos n’accepte pas la collecte', (tester) async {
    await pump(
      tester,
      calendar: ClosureCalendar.of(<PeriodClosure>[
        PeriodClosure(farmId: 'f', month: month, closedAt: now),
      ]),
    );
    await moveTo(tester, 10);

    expect(find.textContaining('clôturé'), findsWidgets);
    expect(save(tester), isNull);
  });
}

class _FakeCollections implements CollectionsRepository {
  _FakeCollections(this.other);

  final EggCollection? other;
  ({int trays, DateTime? day})? sent;

  @override
  Future<List<EggCollection>> recent(String farmId, {int days = 7}) async =>
      const <EggCollection>[];

  @override
  Future<EggCollection?> collectionOn(String farmId, DateTime day) async =>
      DateUtils.isSameDay(other?.collectionDate, day) ? other : null;

  @override
  Future<EggCollection> correct(
    EggCollection collection, {
    required int trays,
    required int units,
    required int broken,
    DateTime? day,
    String? notes,
  }) async {
    sent = (
      trays: trays,
      day: day == null ? null : DateTime(day.year, day.month, day.day),
    );
    throw Exception('le test s’arrête à l’envoi');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}
