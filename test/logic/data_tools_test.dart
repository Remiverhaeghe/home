import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/data_tools.dart';
import 'package:home/logic/reading.dart';

Reading _at(DateTime pAt) => Reading(at: pAt, temp: 20, humidity: 50);

void main() {
  test('les fichiers sont rangés du plus gros au plus petit', () {
    final vSizes = dataSizes({'b.json': '12', 'a.json': '1234', 'c.json': '12'});

    expect(vSizes.map((pSize) => pSize.name), ['a.json', 'b.json', 'c.json']);
    expect(vSizes.first.bytes, 4);
  });

  test('la taille compte les octets, pas les caractères', () {
    expect(dataSizes({'a.json': 'é'}).single.bytes, 2);
  });

  test('les tailles se disent en o, Ko, Mo et Go avec la virgule française', () {
    expect(formatBytes(812), '812 o');
    expect(formatBytes(1024), '1,0 Ko');
    expect(formatBytes(1536), '1,5 Ko');
    expect(formatBytes(2411724), '2,3 Mo');
    expect(formatBytes(3 * 1024 * 1024 * 1024), '3,0 Go');
  });

  test('la purge retire les vieux relevés et garde les capteurs', () {
    final vLimit = DateTime(2026, 1, 1);
    final vResult = purgeReadings([
      Sensor(
        name: 'S1',
        label: 'Salon',
        readings: [_at(DateTime(2025, 12, 31, 23)), _at(vLimit), _at(DateTime(2026, 6, 1))],
      ),
      Sensor(name: 'S2', readings: [_at(DateTime(2024, 5, 1))]),
    ], vLimit);

    expect(vResult.removed, 2);
    expect(vResult.sensors.first.readings, hasLength(2));
    expect(vResult.sensors.first.label, 'Salon');
    expect(vResult.sensors.last.readings, isEmpty);
  });

  test('l\'alerte de poids part au seuil, pas avant', () {
    expect(dataSizeAlert(dataSizeAlertBytes - 1), isFalse);
    expect(dataSizeAlert(dataSizeAlertBytes), isTrue);
  });
}
