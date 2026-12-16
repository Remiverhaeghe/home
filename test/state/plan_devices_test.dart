import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/ac_units.dart';
import 'package:home/logic/house.dart';
import 'package:home/logic/house_plan.dart';
import 'package:home/logic/reading.dart';
import 'package:home/logic/temp_origin.dart';
import 'package:home/state/ac_controller.dart';
import 'package:home/state/plan_devices.dart';
import 'package:home/storage/ac_store.dart';

import '../support/fake_daikin.dart';

void main() {
  test('capteurs et clims locales deviennent des appareils posables', () async {
    final vAc = AcController(
      MemoryAcStore([const AcUnit(name: 'Salon', host: '192.168.1.20')]),
      FakeDaikinLink(),
    );
    await vAc.load();

    final vInfos = planDeviceInfos(
      sensors: [
        Sensor(
          name: 'a',
          label: 'Séjour',
          readings: [Reading(at: DateTime(2026, 12, 1), temp: 19.5, humidity: 55)],
        ),
        const Sensor(name: 'b'),
      ],
      ac: vAc,
    );

    expect(vInfos.map((pInfo) => (pInfo.kind, pInfo.ref, pInfo.name)), [
      (PlanDeviceKind.sensor, 'a', 'Séjour'),
      (PlanDeviceKind.sensor, 'b', 'b'),
      (PlanDeviceKind.clim, '192.168.1.20', 'Salon'),
    ]);
    expect(vInfos.first.temp, 19.5);
    expect(vInfos[1].temp, isNull);
  });

  test('sans source, aucun appareil', () {
    expect(planDeviceInfos(), isEmpty);
  });

  test('la pièce d\'un capteur, ou du capteur lié à une clim, est connue', () async {
    final vAc = AcController(
      MemoryAcStore([const AcUnit(name: 'Clim', host: '10.0.0.5', sensorName: 'a')]),
      FakeDaikinLink(),
    );
    await vAc.load();
    const vHouse = House(
      places: {
        'a': SensorPlace(room: 'Salon', floor: 0),
        'b': SensorPlace(outdoor: true),
      },
    );

    final vInfos = planDeviceInfos(
      sensors: const [
        Sensor(name: 'a'),
        Sensor(name: 'b'),
        Sensor(name: 'c'),
      ],
      ac: vAc,
      house: vHouse,
    );

    expect(vInfos.map((pInfo) => pInfo.room), ['Salon', null, null, 'Salon']);
  });

  test('chaque température dit sa source, son modèle et l\'heure de sa mesure', () async {
    final vReadAt = DateTime(2026, 12, 16, 9, 30);
    final vAc = AcController(
      MemoryAcStore([const AcUnit(name: 'Salon', host: '192.168.1.20')]),
      FakeDaikinLink()..states['192.168.1.20'] = FakeDaikinLink.coolingAt22(),
      clock: () => vReadAt,
    );
    await vAc.load();
    expect(vAc.readAtOf('192.168.1.20'), isNull);
    await vAc.refresh();

    final vInfos = planDeviceInfos(
      sensors: [
        Sensor(
          name: 'TP357S (5D8A)',
          readings: [Reading(at: DateTime(2026, 12, 16, 9), temp: 19.5, humidity: 55)],
        ),
        const Sensor(name: 'Sans relevé'),
      ],
      ac: vAc,
    );

    expect(vInfos[0].tempSource, TempSource.sensor);
    expect(vInfos[0].tempModel, 'TP357S');
    expect(vInfos[0].tempAt, DateTime(2026, 12, 16, 9));
    expect(vInfos[1].tempSource, isNull);
    expect(vInfos[2].tempSource, TempSource.climProbe);
    expect(vInfos[2].tempAt, vReadAt);
  });
}
