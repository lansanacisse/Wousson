import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../insights/presentation/insights_providers.dart'
    show livestockMetricsProvider, productionMetricsProvider;
import '../domain/farm_population.dart';
import '../domain/livestock_category.dart';
import '../domain/livestock_event.dart';

/// Providers du cheptel.
///
/// `FutureProvider` et non `StreamProvider` : il n'y a plus de base locale
/// qui republie a chaque ecriture (ADR-008). Un ecran qui vient de saisir
/// invalide le provider concerne pour relire le serveur.
///
/// LA CLE EST LA FERME. Ni lot ni batiment : voir ADR-009.

/// Effectif courant d'une ferme.
final farmPopulationProvider = FutureProvider.family<FarmPopulation, String>((
  ref,
  farmId,
) {
  return ref.watch(livestockRepositoryProvider).population(farmId);
});

/// Ce qui peut sortir d'une categorie a une date : la borne de toute saisie
/// qui retire des betes. Celle du jour choisi, pas celle d'aujourd'hui.
///
/// [day] doit etre un jour de production (`productionDay`), sans quoi deux
/// heures du meme jour feraient deux lectures.
typedef RemovableKey = ({
  String farmId,
  LivestockCategory category,
  DateTime day,
});

final removableCountProvider = FutureProvider.autoDispose
    .family<int, RemovableKey>((ref, key) {
      return ref
          .watch(livestockRepositoryProvider)
          .removableFrom(key.farmId, key.category, key.day);
    });

/// Derniers mouvements de cheptel d'une ferme.
final livestockEventsProvider =
    FutureProvider.family<List<LivestockEvent>, String>((ref, farmId) {
      return ref.watch(livestockRepositoryProvider).events(farmId);
    });

/// Relit tout ce qui depend de l'effectif de la ferme, apres une saisie.
///
/// Le taux de ponte en fait partie : les pondeuses sont son denominateur.
void invalidateLivestock(WidgetRef ref, String farmId) {
  ref
    ..invalidate(livestockEventsProvider(farmId))
    ..invalidate(farmPopulationProvider(farmId))
    ..invalidate(livestockMetricsProvider)
    ..invalidate(productionMetricsProvider);
}

/// Causes de mortalite proposees a la saisie.
///
/// Elles vivaient en dur dans `MortalityScreen`. Elles viennent de la base,
/// par organisation : une ferme peut en ajouter ou en retirer sans qu'on
/// recompile quoi que ce soit.
final mortalityCausesProvider = FutureProvider<List<String>>((ref) async {
  final context = await ref.watch(userContextProvider.future);
  if (!context.isOrganizationMember) return const <String>[];

  return ref
      .watch(mortalityCausesRepositoryProvider)
      .active(context.organizationId!);
});
