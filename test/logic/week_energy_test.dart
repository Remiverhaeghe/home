import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/energy_insights.dart';
import 'package:home/logic/heating_costs.dart';
import 'package:home/logic/pellet_runs.dart';
import 'package:home/logic/week_energy.dart';

void main() {
  final vNow = DateTime(2026, 12, 8);
  const vRuns = AcRuns(
    logs: {
      'a': RunLog(minutesByDay: {'2026-12-07': 120}),
      'b': RunLog(minutesByDay: {'2026-12-06': 60}),
      'c': RunLog(minutesByDay: {'2026-12-06': 60}),
    },
    kwByHost: {'a': 1.0, 'b': 2.0},
  );

  test('les clims se somment, celle sans puissance est laissée de côté', () {
    final vEnergy = weekEnergyOf(pRuns: vRuns, pHosts: ['a', 'b', 'c'], pNow: vNow);

    expect(vEnergy.climKwh, 4);
    expect(vEnergy.stoveKwh, isNull);
    expect(vEnergy.climFraction, 1);
  });

  test('le poêle compte les kg brûlés en kWh', () {
    final vPellet = const PelletRuns(minutesByDay: {'2026-12-07': 120}, kgPerHour: 1.5);
    final vEnergy = weekEnergyOf(pRuns: vRuns, pHosts: ['a'], pPellet: vPellet, pNow: vNow);

    expect(vEnergy.stoveKwh, closeTo(3 * pelletKwhPerKg, 1e-9));
    expect(vEnergy.climKwh, 2);
    expect(vEnergy.totalKwh, closeTo(2 + 3 * pelletKwhPerKg, 1e-9));
    expect(vEnergy.climFraction, closeTo(2 / (2 + 3 * pelletKwhPerKg), 1e-9));
  });

  test('sans puissance ni débit, rien n\'est connu', () {
    final vEnergy = weekEnergyOf(pRuns: const AcRuns(), pHosts: ['a'], pNow: vNow);

    expect(vEnergy.isKnown, isFalse);
    expect(vEnergy.climFraction, 0);
  });
}
