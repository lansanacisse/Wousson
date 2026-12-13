import 'package:supabase_flutter/supabase_flutter.dart' as supabase;

import '../domain/farm.dart';

/// Lecture des fermes accessibles.
///
/// Lit Supabase directement, comme tout le reste de l'application depuis
/// ADR-008.
///
/// `app.has_farm_access` filtre cote serveur : un responsable voit toutes
/// les fermes de son organisation, les autres roles uniquement celles ou
/// ils sont rattaches.
///
/// LE FILTRE `organization_id` N'EST PAS UNE PROTECTION. Il borne la liste a
/// l'organisation courante ; RLS reste ce qui isole.
class FarmsRepository {
  const FarmsRepository(this._client);

  final supabase.SupabaseClient _client;

  Future<List<Farm>> accessibleFarms(String organizationId) async {
    final rows = await _client
        .from('farms')
        .select('id, name, location, is_active, created_at')
        .eq('organization_id', organizationId)
        .eq('is_active', true)
        .order('name');

    return rows.map(Farm.fromRow).toList(growable: false);
  }

  /// Derniere ferme choisie dans [organizationId] (ADR-060), ou `null`.
  ///
  /// RLS ne rend la ligne que si la ferme est encore accessible : une
  /// ferme supprimee ou detachee retombe sur la ferme par defaut.
  Future<String?> selectedFarm(String organizationId) async {
    final row = await _client
        .from('farm_selections')
        .select('farm_id')
        .eq('organization_id', organizationId)
        .maybeSingle();
    return row?['farm_id'] as String?;
  }

  /// Garde [farmId] comme ferme choisie, dans le compte (ADR-060).
  Future<void> saveSelectedFarm(String farmId) => _client.rpc<void>(
    'set_selected_farm',
    params: <String, Object?>{'p_farm_id': farmId},
  );

  /// Ouvre une ferme dans l'organisation (ADR-042) et rend son identifiant.
  ///
  /// [operationId] rend l'appel rejouable : un second appui apres une
  /// reponse perdue retrouve la ferme deja ouverte.
  Future<String> createFarm({
    required String organizationId,
    required String name,
    required String operationId,
    String? location,
  }) async {
    final result = await _client.rpc<dynamic>(
      'create_farm',
      params: <String, Object?>{
        'p_organization_id': organizationId,
        'p_name': name.trim(),
        'p_operation_id': operationId,
        'p_location': location?.trim(),
      },
    );
    return (result as Map<String, dynamic>)['farm_id'] as String;
  }
}
