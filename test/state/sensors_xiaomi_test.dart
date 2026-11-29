import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/xiaomi_atc.dart';
import 'package:home/state/sensors_controller.dart';
import 'package:home/storage/sensor_store.dart';

import '../support/fake_xiaomi.dart';

AtcReading _reading(String pMac, double pTemp, double pHumidity) => (
  mac: pMac,
  temp: pTemp,
  humidity: pHumidity,
  batteryPercent: 80,
  batteryMilliVolts: 3000,
);

void main() {
  final vNow = DateTime(2026, 11, 29, 20);

  test('le nom d\'un capteur Xiaomi tient dans les trois derniers octets de son adresse', () {
    expect(xiaomiSensorName('A4:C1:38:11:22:33'), 'Xiaomi 112233');
    expect(xiaomiSensorName('court'), 'Xiaomi court');
  });

  test('la dernière mesure annoncée de chaque capteur est rangée', () async {
    final vController = SensorsController(MemorySensorStore());
    await vController.load();
    final vLink = FakeXiaomiLink([
      _reading('A4:C1:38:11:22:33', 20.5, 50),
      _reading('A4:C1:38:11:22:33', 21.0, 49),
      _reading('A4:C1:38:AA:BB:CC', 18.0, 60),
    ]);

    final vHeard = await vController.refreshFromXiaomi(vLink, pClock: () => vNow);

    expect(vHeard, 2);
    final vFirst = vController.sensors.firstWhere((pSensor) => pSensor.name == 'Xiaomi 112233');
    expect(vFirst.readings.single.temp, 21.0);
    expect(vFirst.readings.single.humidity, 49);
    expect(vFirst.readings.single.at, vNow);
    expect(vController.sensors.any((pSensor) => pSensor.name == 'Xiaomi AABBCC'), isTrue);
  });

  test('un Bluetooth coupé ne range rien et ne plante pas', () async {
    final vController = SensorsController(MemorySensorStore());
    await vController.load();

    final vHeard = await vController.refreshFromXiaomi(FakeXiaomiLink(const [], fails: true));

    expect(vHeard, 0);
    expect(vController.sensors, isEmpty);
  });
}
