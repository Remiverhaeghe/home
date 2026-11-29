import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/old_readings.dart';
import 'package:home/logic/reading.dart';

final _now = DateTime(2026, 11, 29, 10);

Reading _at(DateTime pAt) => Reading(at: pAt, temp: 20.04, humidity: 50);

void main() {
  final vOld = DateTime(2024, 10, 1);
  final vRecent = DateTime(2026, 6, 1);
  final vSensors = [
    Sensor(name: 'salon', label: 'Salon', readings: [_at(vOld), _at(vRecent)]),
    Sensor(name: 'a"b', readings: [_at(vOld)]),
  ];

  test('les relevés de plus de deux ans sont comptés, tous capteurs confondus', () {
    expect(oldReadingCount(vSensors, _now), 2);
    expect(oldReadingCount(const [], _now), 0);
  });

  test('le CSV ne garde que les vieux relevés, noms entre guillemets', () {
    final vLines = oldReadingsCsv(vSensors, _now).trim().split('\n');

    expect(vLines.first, 'capteur,date,temperature,humidite');
    expect(vLines, hasLength(3));
    expect(vLines[1], '"salon",2024-10-01T00:00:00.000,20.0,50');
    expect(vLines[2], startsWith('"a""b",'));
  });

  test('retirer les vieux relevés garde le capteur, son nom donné et ses relevés récents', () {
    final vKept = withoutOldReadings(vSensors, _now);

    expect(vKept.first.readings.single.at, vRecent);
    expect(vKept.first.label, 'Salon');
    expect(vKept.last.readings, isEmpty);
    expect(vKept.last.name, 'a"b');
  });

  test('la limite est stricte : un relevé d\'exactement deux ans est gardé', () {
    final vEdge = Sensor(name: 'x', readings: [_at(_now.subtract(oldReadingAfter))]);

    expect(oldReadingCount([vEdge], _now), 0);
  });

  test('nom du fichier d\'archive', () {
    expect(oldReadingsFileName(DateTime(2026, 3, 5)), 'home-releves-anciens-2026-03-05.csv.gz');
  });
}
