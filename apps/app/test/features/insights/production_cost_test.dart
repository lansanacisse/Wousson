import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/features/insights/domain/period_metrics.dart';

/// Un cout par alveole inconnu ne s'affiche pas « 0,00 ».
void main() {
  double? perTray({Object? production, Object? tray}) =>
      ProductionCostMetrics.fromRow(<String, dynamic>{
        'period_start': '2026-12-01',
        'period_end': '2026-12-31',
        'currency': 'EUR',
        'total_eggs': 300,
        'production_cost': production,
        'cost_per_tray': tray,
      }).costPerTray;

  test('des œufs sans aucun coût saisi : coût inconnu', () {
    expect(perTray(production: 0, tray: 0), isNull);
    expect(perTray(production: '0.00', tray: '0.00'), isNull);
  });

  test('un coût saisi se lit, même petit', () {
    expect(perTray(production: 20, tray: 2), 2);
    expect(perTray(production: 0.02, tray: 0), 0);
  });

  test('un coût que le serveur ne connaît pas reste inconnu', () {
    expect(perTray(production: 20), isNull);
  });
}
