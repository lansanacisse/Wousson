import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:wousson/app/app.dart';
import 'package:wousson/app/providers.dart';
import 'package:wousson/app/shell/app_shell.dart';
import 'package:wousson/app/shell/navigation_groups.dart';
import 'package:wousson/app/shell/navigation_layout.dart';
import 'package:wousson/core/auth/auth_repository.dart';
import 'package:wousson/core/permissions/access_control.dart';
import 'package:wousson/core/permissions/access_scope.dart';
import 'package:wousson/core/permissions/permissions.dart';
import 'package:wousson/core/permissions/roles.dart';
import 'package:wousson/features/finance/presentation/finance_providers.dart';
import 'package:wousson/features/insights/data/insights_repository.dart';
import 'package:wousson/features/insights/domain/period.dart';
import 'package:wousson/features/insights/domain/period_metrics.dart';
import 'package:wousson/features/insights/presentation/insights_providers.dart';
import 'package:wousson/features/livestock/domain/farm_population.dart';
import 'package:wousson/features/livestock/presentation/livestock_providers.dart';
import 'package:wousson/features/notifications/domain/app_notification.dart';
import 'package:wousson/features/notifications/presentation/notifications_providers.dart';
import 'package:wousson/features/overview/application/home_activity.dart';
import 'package:wousson/features/overview/application/home_layout_provider.dart';
import 'package:wousson/features/overview/domain/home_layout.dart';
import 'package:wousson/features/production/domain/egg_collection.dart';
import 'package:wousson/features/production/presentation/collection_providers.dart';
import 'package:wousson/shared/widgets/wousson_section_bar.dart';

import 'router_test.dart' show FakeAuthRepository;

/// L'onglet Argent regroupe ventes, depenses, creances et marges (ADR-062).
///
/// Recette du 13 decembre : ouvrir les depenses depuis l'accueil marquait
/// l'onglet Accueil, et rien sous Argent n'y menait.
void main() {
  AccessControl accessFor(OrgRole role) => AccessControl(scopeFor(role));

  group('Onglet marqué', () {
    final manager = tabsFor(accessFor(OrgRole.farmManager));
    final operator = tabsFor(accessFor(OrgRole.farmOperator));
    String marked(List<AppTab> tabs, String path) =>
        tabs[selectedTabIndex(tabs, path)].path;

    for (final path in <String>[
      '/sales',
      '/expenses',
      '/receivables',
      '/margins',
    ]) {
      test('responsable : $path est sous Argent', () {
        expect(marked(manager, path), '/sales');
        expect(manager[selectedTabIndex(manager, path)].label, NavLabel.money);
      });
    }

    test('responsable : le bilan reste là où il était', () {
      expect(marked(manager, '/bilan'), '/home');
    });

    test('gestionnaire : sa barre ne change pas', () {
      expect(marked(operator, '/sales'), '/sales');
      expect(marked(operator, '/expenses'), '/expenses');
      // Créances vient de « Autres fonctionnalités », sur Compte.
      expect(marked(operator, '/receivables'), '/account');
      expect(operator.every((tab) => tab.sections.isEmpty), isTrue);
    });
  });

  group('Rubriques', () {
    test('le responsable voit les quatre, dans l’ordre', () {
      for (final path in <String>['/sales', '/expenses', '/margins']) {
        expect(
          sectionsFor(
            accessFor(OrgRole.farmManager),
            path,
          ).map((route) => route.path),
          <String>['/sales', '/expenses', '/receivables', '/margins'],
        );
      }
    });

    test('hors de l’onglet Argent, aucune rubrique', () {
      final access = accessFor(OrgRole.farmManager);
      expect(sectionsFor(access, '/home'), isEmpty);
      expect(sectionsFor(access, '/bilan'), isEmpty);
      expect(sectionsFor(access, '/livestock'), isEmpty);
    });

    test('le gestionnaire n’en a aucune', () {
      final access = accessFor(OrgRole.farmOperator);
      for (final path in <String>['/sales', '/expenses', '/receivables']) {
        expect(sectionsFor(access, path), isEmpty);
      }
    });

    test('une permission absente retire sa rubrique, pas l’onglet', () {
      final access = _Without(scopeFor(OrgRole.farmManager), <String>{
        Permissions.reportsRead,
      });
      expect(sectionsFor(access, '/sales').map((route) => route.path), <String>[
        '/sales',
        '/expenses',
        '/receivables',
      ]);
      // Sans rubrique Marges, l'écran ne se perd pas : il n'est plus
      // promis nulle part.
      expect(
        extrasFor(access).map((tab) => tab.path),
        isNot(contains('/margins')),
      );
    });

    test('une seule rubrique permise : pas de sélecteur', () {
      final access = _Without(scopeFor(OrgRole.farmManager), <String>{
        Permissions.reportsRead,
        Permissions.salesRead,
        Permissions.expensesRead,
      });
      expect(sectionsFor(access, '/sales'), isEmpty);
    });
  });

  group('À l’écran', () {
    Future<ProviderContainer> pump(
      WidgetTester tester, {
      required OrgRole role,
      Size size = const Size(375, 900),
    }) async {
      tester.view
        ..physicalSize = size
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      const user = AuthUser(id: 'user-1', email: 'resp@test.invalid');
      final auth = FakeAuthRepository(user);
      addTearDown(auth.dispose);

      final container = ProviderContainer(
        overrides: [
          authRepositoryProvider.overrideWithValue(auth),
          authUserProvider.overrideWith((ref) => Stream<AuthUser?>.value(user)),
          accessScopeProvider.overrideWith((ref) async => scopeFor(role)),
          insightsRepositoryProvider.overrideWithValue(_Insights()),
          workingCurrencyProvider.overrideWithValue('GNF'),
          farmPopulationProvider.overrideWith(
            (ref, farmId) async => FarmPopulation(farmId: farmId, layers: 0),
          ),
          receivablesProvider.overrideWith((ref, farmId) async => const []),
          homeActivityProvider.overrideWith(
            (ref, farmId) async => const <HomeActivity>[],
          ),
          notificationsProvider.overrideWith(
            (ref) async => const <AppNotification>[],
          ),
          homeLayoutProvider.overrideWith((ref) async => HomeLayout.standard),
          recentCollectionsProvider.overrideWith(
            (ref, farmId) async => const <EggCollection>[],
          ),
          todayCollectionProvider.overrideWith((ref, farmId) async => null),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const WoussonApp(),
        ),
      );
      await tester.pumpAndSettle();
      return container;
    }

    void go(WidgetTester tester, String path) =>
        GoRouter.of(tester.element(find.byType(AppShell))).go(path);

    int markedTab(WidgetTester tester) =>
        tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex;

    // L'accueil construit ses cartes a la demande : on fait defiler
    // jusqu'a la carte voulue.
    Future<void> reveal(WidgetTester tester, Finder target) async {
      await tester.scrollUntilVisible(
        target,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
    }

    Finder inSections(String label) => find.descendant(
      of: find.byType(WoussonSectionBar),
      matching: find.text(label),
    );

    testWidgets('une carte de l’accueil ouvre sa liste sous Argent', (
      tester,
    ) async {
      await pump(tester, role: OrgRole.farmManager);
      expect(markedTab(tester), 0);
      expect(find.byType(WoussonSectionBar), findsNothing);

      final owed = find.text('Total des créances');
      await reveal(tester, owed);
      await tester.tap(owed);
      await tester.pumpAndSettle();

      expect(markedTab(tester), 3, reason: 'Argent, et non plus Accueil');
      final bar = tester.widget<WoussonSectionBar>(
        find.byType(WoussonSectionBar),
      );
      expect(bar.labels, <String>['Ventes', 'Dépenses', 'Créances', 'Marges']);
      expect(bar.selected, 2);
    });

    testWidgets('la marge de l’accueil ouvre Marges sous Argent', (
      tester,
    ) async {
      await pump(tester, role: OrgRole.farmManager);

      final detail = find.text('Voir le détail');
      await reveal(tester, detail);
      await tester.tap(detail);
      await tester.pumpAndSettle();

      expect(markedTab(tester), 3);
      expect(
        tester
            .widget<WoussonSectionBar>(find.byType(WoussonSectionBar))
            .selected,
        3,
      );
    });

    testWidgets('changer de rubrique garde l’onglet et la période', (
      tester,
    ) async {
      final container = await pump(tester, role: OrgRole.farmManager);
      go(tester, '/sales');
      await tester.pumpAndSettle();
      expect(markedTab(tester), 3);

      final now = DateTime.now();
      final first = PeriodFocus(PeriodGrain.day, DateTime(now.year, now.month));
      container.read(selectedPeriodProvider.notifier).select(first);
      await tester.pumpAndSettle();

      await tester.tap(inSections('Dépenses'));
      await tester.pumpAndSettle();

      expect(markedTab(tester), 3);
      expect(
        tester
            .widget<WoussonSectionBar>(find.byType(WoussonSectionBar))
            .selected,
        1,
      );
      expect(container.read(selectedPeriodProvider), first);

      // L'onglet lui-même, touché dans la barre, rouvre les ventes.
      await tester.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text('Argent'),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<WoussonSectionBar>(find.byType(WoussonSectionBar))
            .selected,
        0,
      );
    });

    testWidgets('800 px : barre basse et rubriques', (tester) async {
      await pump(tester, role: OrgRole.farmManager, size: const Size(800, 900));
      go(tester, '/receivables');
      await tester.pumpAndSettle();

      expect(markedTab(tester), 3);
      expect(find.byType(WoussonSectionBar), findsOneWidget);
    });

    testWidgets('grand écran : la barre latérale suffit', (tester) async {
      await pump(
        tester,
        role: OrgRole.farmManager,
        size: const Size(1400, 900),
      );
      go(tester, '/expenses');
      await tester.pumpAndSettle();

      expect(find.byType(WoussonSectionBar), findsNothing);
    });

    testWidgets('le gestionnaire garde ses onglets, sans rubriques', (
      tester,
    ) async {
      await pump(tester, role: OrgRole.farmOperator);
      for (final path in <String>['/sales', '/expenses', '/receivables']) {
        go(tester, path);
        await tester.pumpAndSettle();
        expect(find.byType(WoussonSectionBar), findsNothing, reason: path);
      }
    });
  });
}

AccessScope scopeFor(OrgRole role) => AccessScope(
  userId: 'user-1',
  organizationId: 'org-a',
  role: role,
  duties: role == OrgRole.farmOperator
      ? MemberDuty.values.toSet()
      : const <MemberDuty>{},
  status: MemberStatus.active,
  farmIds: const <String>{'farm-a'},
);

/// Un membre a qui l'on retire des permissions, pour verifier le filtrage
/// par `access.can` et non par role.
class _Without extends AccessControl {
  const _Without(super.scope, this.denied);

  final Set<String> denied;

  @override
  bool can(String permission) =>
      !denied.contains(permission) && super.can(permission);
}

/// Un mois de ventes, de depenses et de marge ; le reste est vide.
class _Insights implements InsightsRepository {
  @override
  Future<List<FinanceMetrics>> finance(
    String farmId,
    PeriodWindow window,
  ) async => <FinanceMetrics>[
    FinanceMetrics(
      period: PeriodBounds(start: window.from, end: window.to),
      currency: 'GNF',
      expenses: 1500000,
      sales: 4000000,
      collected: 0,
      margin: 2500000,
    ),
  ];

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      Future<List<dynamic>>.value(const <dynamic>[]);
}
