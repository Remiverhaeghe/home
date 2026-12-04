import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/ac_units.dart';
import 'package:home/logic/house_plan.dart';
import 'package:home/logic/reading.dart';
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
}
