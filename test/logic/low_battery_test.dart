import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/battery_notes.dart';
import 'package:home/logic/low_battery.dart';
import 'package:home/logic/tp357.dart';

void main() {
  final vNow = DateTime(2026, 12, 12, 23);

  test('seuls les capteurs suivis dont la pile est faible et récente sont signalés', () {
    final vNotes = {
      'A': (level: Tp357Battery.low, at: vNow.subtract(const Duration(hours: 3))),
      'B': (level: Tp357Battery.full, at: vNow),
      'C': (level: Tp357Battery.low, at: vNow.subtract(const Duration(days: 5))),
      'D': (level: Tp357Battery.low, at: vNow),
      'E': (level: Tp357Battery.medium, at: vNow),
    };

    expect(lowBatterySensors(vNotes, ['A', 'B', 'C', 'E', 'inconnu'], vNow), ['A']);
  });

  test('sans note, rien n\'est signalé', () {
    expect(lowBatterySensors({}, ['A'], vNow), isEmpty);
  });

  test('le texte dit un capteur ou plusieurs', () {
    expect(lowBatteryNotice(['A']).title, 'Une pile est faible');
    expect(lowBatteryNotice(['A', 'B']).title, '2 piles sont faibles');
    expect(lowBatteryNotice(['A', 'B']).body, contains('A, B'));
  });
}
