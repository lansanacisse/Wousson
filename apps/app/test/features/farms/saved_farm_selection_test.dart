import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/app/providers.dart';
import 'package:wousson/core/identity/user_context.dart';
import 'package:wousson/core/permissions/roles.dart';
import 'package:wousson/features/farms/data/farms_repository.dart';
import 'package:wousson/features/farms/domain/farm.dart';

/// La ferme choisie se garde dans le compte (ADR-060).
void main() {
  final ancienne = Farm(
    id: 'f-a',
    name: 'Ancienne',
    createdAt: DateTime.utc(2026, 9),
  );
  final recente = Farm(
    id: 'f-b',
    name: 'Récente',
    createdAt: DateTime.utc(2026, 11),
  );

  Future<ProviderContainer> ouvrir(_FakeFarms depot) async {
    final container = ProviderContainer(
      overrides: [
        userContextProvider.overrideWith(
          (ref) async => const UserContext(
            userId: 'u',
            isPlatformAdmin: false,
            organizationId: 'org',
            role: OrgRole.farmManager,
            status: MemberStatus.active,
            farmIds: {'f-a', 'f-b'},
          ),
        ),
        accessibleFarmsProvider.overrideWith(
          (ref) async => <Farm>[ancienne, recente],
        ),
        farmsRepositoryProvider.overrideWithValue(depot),
      ],
    );
    addTearDown(container.dispose);
    final sub = container.listen(currentFarmIdProvider, (_, _) {});
    addTearDown(sub.close);

    await container.read(accessScopeProvider.future);
    await container.read(accessibleFarmsProvider.future);
    await container.read(savedFarmSelectionProvider.future);
    return container;
  }

  test('la ferme enregistrée s’ouvre au démarrage', () async {
    final depot = _FakeFarms(saved: 'f-b');
    final container = await ouvrir(depot);

    expect(container.read(currentFarmIdProvider), 'f-b');
    expect(depot.readOrganizations, <String>['org']);
  });

  test('sans ligne, la plus ancienne ferme', () async {
    final container = await ouvrir(_FakeFarms());
    expect(container.read(currentFarmIdProvider), 'f-a');
  });

  test('une ferme enregistrée hors périmètre est ignorée', () async {
    final container = await ouvrir(_FakeFarms(saved: 'f-z'));
    expect(container.read(currentFarmIdProvider), 'f-a');
  });

  test('une lecture échouée ouvre la ferme par défaut', () async {
    final container = await ouvrir(_FakeFarms(readFails: true));
    expect(container.read(currentFarmIdProvider), 'f-a');
  });

  test('choisir une ferme l’enregistre dans le compte', () async {
    final depot = _FakeFarms();
    final container = await ouvrir(depot);

    container.read(currentFarmIdProvider.notifier).select('f-b');
    await pumpEventQueue();

    expect(container.read(currentFarmIdProvider), 'f-b');
    expect(depot.saved, 'f-b');
  });

  test('un enregistrement refusé garde la ferme pour la session', () async {
    final depot = _FakeFarms(writeFails: true);
    final container = await ouvrir(depot);

    container.read(currentFarmIdProvider.notifier).select('f-b');
    await pumpEventQueue();

    expect(container.read(currentFarmIdProvider), 'f-b');
    expect(depot.writes, <String>['f-b']);
  });
}

class _FakeFarms implements FarmsRepository {
  _FakeFarms({this.saved, this.readFails = false, this.writeFails = false});

  String? saved;
  final bool readFails;
  final bool writeFails;
  final List<String> readOrganizations = <String>[];
  final List<String> writes = <String>[];

  @override
  Future<String?> selectedFarm(String organizationId) async {
    readOrganizations.add(organizationId);
    if (readFails) throw Exception('Réseau coupé');
    return saved;
  }

  @override
  Future<void> saveSelectedFarm(String farmId) async {
    writes.add(farmId);
    if (writeFails) throw Exception('Ferme hors de votre périmètre');
    saved = farmId;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
