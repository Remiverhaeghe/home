import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/battery_notes.dart';
import 'package:home/logic/tp357.dart';

void main() {
  test('les paliers de pile s\'écrivent puis se relisent', () {
    final vNotes = {
      'TP357S (D455)': (level: Tp357Battery.full, at: DateTime(2026, 12, 12, 23)),
      'TP357S (BF78)': (level: Tp357Battery.low, at: DateTime(2026, 12, 12, 22)),
    };

    final vBack = parseBatteryNotes(batteryNotesJson(vNotes));

    expect(vBack['TP357S (D455)']!.level, Tp357Battery.full);
    expect(vBack['TP357S (BF78)']!.at, DateTime(2026, 12, 12, 22));
  });

  test('un fichier abîmé ou une entrée inconnue donne moins de notes', () {
    expect(parseBatteryNotes('pas du json'), isEmpty);
    expect(parseBatteryNotes('[1]'), isEmpty);
    const vText =
        '{"a": {"niveau": "full", "date": "2026-12-12T23:00:00"},'
        ' "b": {"niveau": "énorme", "date": "2026-12-12T23:00:00"},'
        ' "c": {"niveau": "low", "date": "hier"}, "d": 3}';

    expect(parseBatteryNotes(vText).keys, ['a']);
  });
}
