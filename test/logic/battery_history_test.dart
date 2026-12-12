import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/battery_history.dart';
import 'package:home/logic/tp357.dart';

void main() {
  final vStart = DateTime(2026, 6, 1);

  test('un palier identique au dernier n\'ajoute rien', () {
    final vSteps = addBatteryStep(const [], (level: Tp357Battery.full, at: vStart));

    expect(
      addBatteryStep(vSteps, (level: Tp357Battery.full, at: vStart.add(const Duration(days: 2)))),
      vSteps,
    );
    expect(
      addBatteryStep(vSteps, (
        level: Tp357Battery.medium,
        at: vStart.add(const Duration(days: 2)),
      )).length,
      2,
    );
  });

  test('sans baisse observée, pas d\'estimation', () {
    final vSteps = [(level: Tp357Battery.full, at: vStart)];
    final vOutlook = batteryOutlook(vSteps, vStart.add(const Duration(days: 40)));

    expect(vOutlook.since, vStart);
    expect(vOutlook.previousStage, isNull);
    expect(vOutlook.estimatedLeft, isNull);
  });

  test('après une baisse, le reste vaut la durée du palier précédent moins le temps écoulé', () {
    final vDrop = vStart.add(const Duration(days: 100));
    final vSteps = [
      (level: Tp357Battery.full, at: vStart),
      (level: Tp357Battery.medium, at: vDrop),
    ];

    final vOutlook = batteryOutlook(vSteps, vDrop.add(const Duration(days: 30)));

    expect(vOutlook.previousStage, const Duration(days: 100));
    expect(vOutlook.estimatedLeft, const Duration(days: 70));
  });

  test('un palier plus long que le précédent ne donne plus d\'estimation', () {
    final vDrop = vStart.add(const Duration(days: 10));
    final vSteps = [
      (level: Tp357Battery.full, at: vStart),
      (level: Tp357Battery.medium, at: vDrop),
    ];

    expect(batteryOutlook(vSteps, vDrop.add(const Duration(days: 20))).estimatedLeft, isNull);
  });

  test('un palier qui remonte (pile changée) ne donne pas de durée', () {
    final vSteps = [
      (level: Tp357Battery.low, at: vStart),
      (level: Tp357Battery.full, at: vStart.add(const Duration(days: 5))),
    ];

    expect(batteryOutlook(vSteps, vStart.add(const Duration(days: 6))).previousStage, isNull);
  });

  test('le fichier se relit, et un fichier abîmé donne une liste vide', () {
    final vHistory = {
      'A': [(level: Tp357Battery.full, at: vStart)],
    };

    expect(parseBatteryHistory(batteryHistoryJson(vHistory)), vHistory);
    expect(parseBatteryHistory('{'), isEmpty);
    expect(parseBatteryHistory('{"A":[["inconnu","2026-06-01T00:00:00"],"?"]}')['A'], isEmpty);
  });

  test('le nombre de changements gardés est plafonné', () {
    var vSteps = <BatteryStep>[];
    for (var vIndex = 0; vIndex < batteryMaxSteps + 5; vIndex++) {
      vSteps = addBatteryStep(vSteps, (
        level: vIndex.isEven ? Tp357Battery.full : Tp357Battery.low,
        at: vStart.add(Duration(days: vIndex)),
      ));
    }

    expect(vSteps.length, batteryMaxSteps);
  });
}
