import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/heating_costs.dart';
import 'package:home/logic/monthly_costs.dart';

void main() {
  const vHost = '192.168.1.20';
  final vNow = DateTime(2026, 12, 11, 12);

  AcRuns runs({double? pPrice = 0.2, Map<String, int>? pMinutes}) => AcRuns(
    kwByHost: const {vHost: 1.0},
    pricePerKwh: pPrice,
    logs: {vHost: RunLog(minutesByDay: pMinutes ?? const {})},
  );

  test('sans prix ni relevé, aucun mois', () {
    expect(monthlyCosts(runs(pPrice: null), [vHost], vNow), isEmpty);
    expect(monthlyCosts(runs(), [vHost], vNow), isEmpty);
  });

  test('chaque mois compte ses heures, du plus ancien au plus récent', () {
    final vMonths = monthlyCosts(
      runs(pMinutes: {'2026-10-15': 600, '2026-11-02': 120, '2026-12-05': 60}),
      [vHost],
      vNow,
    );

    expect(vMonths.map((pMonth) => pMonth.month.month), [10, 11, 12]);
    expect(vMonths[0].total, closeTo(2.0, 0.001));
    expect(vMonths[1].total, closeTo(0.4, 0.001));
    expect(vMonths[2].byHost[vHost], closeTo(0.2, 0.001));
  });

  test('un mois vide entre deux mois de dépense est gardé', () {
    final vMonths = monthlyCosts(runs(pMinutes: {'2026-09-10': 60, '2026-12-05': 60}), [
      vHost,
    ], vNow);

    expect(vMonths.map((pMonth) => pMonth.month.month), [9, 10, 11, 12]);
    expect(vMonths[1].total, 0);
  });

  test('seuls les mois demandés sont rendus', () {
    final vMonths = monthlyCosts(
      runs(pMinutes: {'2026-01-10': 60, '2026-12-05': 60}),
      [vHost],
      vNow,
      pMonths: 3,
    );

    expect(vMonths.map((pMonth) => pMonth.month.month), [12]);
  });
}
