import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/features/inventory/domain/inventory.dart';
import 'package:wousson/features/inventory/presentation/inventory_providers.dart';
import 'package:wousson/l10n/generated/app_localizations.dart';
import 'package:wousson/shared/models/measurement_unit.dart';

/// L'aliment sorti sans prix se lit avec son unité, sans « ,0 » inutile.
void main() {
  StockLine feed(String id, String unit) => StockLine(
    item: InventoryItem(
      id: id,
      organizationId: 'org',
      farmId: 'farm-1',
      name: id,
      category: InventoryCategory.feed,
      unit: unit,
    ),
    level: null,
  );

  test('les aliments partagent une unité : c’est la leur', () {
    expect(
      commonFeedUnit(<StockLine>[feed('a', 'sac'), feed('b', 'sac')]),
      'sac',
    );
  });

  test('aucun aliment lu : le kilo, unité proposée à la création', () {
    expect(commonFeedUnit(const <StockLine>[]), 'kg');
  });

  test('des unités différentes ne s’additionnent pas : aucune', () {
    expect(
      commonFeedUnit(<StockLine>[feed('a', 'kg'), feed('b', 'sac')]),
      isNull,
    );
  });

  test('la phrase porte « 300 kg », pas « 300,0 »', () {
    final l = lookupAppLocalizations(const Locale('fr'));
    final text = l.finUnvaluedFeed(MeasurementUnit.describe(300, 'kg', l));

    expect(text, startsWith('300 kg d’aliment'));
    expect(text, isNot(contains('300,0')));
    // ADR-063 : c'est l'achat suivant qui les valorise.
    expect(text, contains('Enregistrez un achat d’aliment'));
  });
}
