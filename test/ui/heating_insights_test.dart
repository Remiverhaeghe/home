import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/ac_units.dart';
import 'package:home/logic/heating_costs.dart';
import 'package:home/logic/house.dart';
import 'package:home/logic/reading.dart';
import 'package:home/state/ac_controller.dart';
import 'package:home/state/house_controller.dart';
import 'package:home/state/sensors_controller.dart';
import 'package:home/storage/ac_runs_store.dart';
import 'package:home/storage/ac_store.dart';
import 'package:home/storage/house_store.dart';
import 'package:home/storage/sensor_store.dart';
import 'package:home/ui/heating_report_screen.dart';

import '../support/fake_daikin.dart';
import '../support/localized.dart';

void main() {
  final vNow = DateTime(2026, 12, 7, 12);

  testWidgets('le bilan croise coût par pièce, saison et préchauffage', (pTester) async {
    pTester.view.physicalSize = const Size(1200, 4000);
    pTester.view.devicePixelRatio = 1;
    addTearDown(pTester.view.reset);
    final vAc = AcController(
      MemoryAcStore(const [AcUnit(name: 'Salon', host: 'a', sensorName: 'S1')]),
      FakeDaikinLink(),
      runsStore: MemoryAcRunsStore(
        const AcRuns(
          logs: {
            'a': RunLog(minutesByDay: {'2026-12-07': 120}),
          },
          kwByHost: {'a': 1.0},
          pricePerKwh: 0.5,
        ),
      ),
    );
    await vAc.load();
    final vHouse = HouseController(
      MemoryHouseStore(const House().withPlace('S1', const SensorPlace(room: 'Salon'))),
    );
    await vHouse.load();
    // Montée de 3 °C en 60 minutes : un préchauffage de 40 minutes pour 2 °C
    final vSensors = SensorsController(
      MemorySensorStore([
        Sensor(
          name: 'S1',
          label: 'Salon',
          readings: [
            for (var vStep = 0; vStep <= 6; vStep++)
              Reading(
                at: vNow.subtract(Duration(minutes: 600 - vStep * 10)),
                temp: 18 + vStep * 0.5,
                humidity: 50,
              ),
          ],
        ),
      ]),
    );
    await vSensors.load();

    await pTester.pumpWidget(
      localized(
        HeatingReportScreen(ac: vAc, sensors: vSensors, house: vHouse, clock: () => vNow),
      ),
    );

    expect(find.byKey(const Key('energy-room-Salon')), findsOneWidget);
    expect(find.text('Salon : 1,00 €'), findsOneWidget);
    expect(find.byKey(const Key('energy-season')), findsOneWidget);
    expect(find.textContaining('2,0 h de clim'), findsOneWidget);
    expect(find.byKey(const Key('energy-preheat-Salon')), findsOneWidget);
    expect(find.textContaining('40 min d\'avance'), findsOneWidget);
    expect(find.byKey(const Key('energy-fuel')), findsNothing);
    expect(find.byKey(const Key('energy-stove-advice')), findsNothing);
  });
}
