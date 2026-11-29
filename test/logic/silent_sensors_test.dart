import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/reading.dart';
import 'package:home/logic/silent_sensors.dart';

void main() {
  final vNow = DateTime(2026, 11, 29, 12);

  Sensor sensor(String pName, Duration? pAgo) => Sensor(
    name: pName,
    readings: pAgo == null ? const [] : [Reading(at: vNow.subtract(pAgo), temp: 20, humidity: 50)],
  );

  test('seuls les capteurs muets depuis plus de sept jours sont listés, le plus long d\'abord', () {
    final vList = silentSensors([
      sensor('recent', const Duration(days: 1)),
      sensor('huit', const Duration(days: 8)),
      sensor('vingt', const Duration(days: 20)),
      sensor('pile', silentSensorAfter),
      sensor('vide', null),
    ], vNow);

    expect(vList.map((pItem) => pItem.sensor.name), ['vingt', 'huit']);
    expect(vList.first.silentFor, const Duration(days: 20));
    expect(vList.first.last, vNow.subtract(const Duration(days: 20)));
  });

  test('aucun capteur, aucun muet', () {
    expect(silentSensors(const [], vNow), isEmpty);
  });

  test('le nom du fichier d\'archive ne garde que des caractères sûrs', () {
    expect(archiveFileName('TP357S (B5D0)'), 'home-archive-TP357S_B5D0.json');
    expect(archiveFileName('../etc/x'), 'home-archive-etc_x.json');
    expect(archiveFileName('éé'), 'home-archive-capteur.json');
  });
}
