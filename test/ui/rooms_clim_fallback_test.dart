import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/house.dart';
import 'package:home/logic/probes.dart';
import 'package:home/logic/reading.dart';
import 'package:home/state/house_controller.dart';
import 'package:home/state/sensors_controller.dart';
import 'package:home/storage/house_store.dart';
import 'package:home/storage/probe_store.dart';
import 'package:home/storage/sensor_store.dart';
import 'package:home/ui/rooms_screen.dart';

import '../support/localized.dart';

void main() {
  final vNow = DateTime(2026, 12, 26, 12);
  const vHouse = House(
    places: {
      'a': SensorPlace(room: 'Salon', floor: 0),
      'clim:10.0.0.5': SensorPlace(room: 'Salon', floor: 0),
    },
  );

  Future<(SensorsController, HouseController)> setup(DateTime pSensorAt, DateTime pProbeAt) async {
    final vSensors = SensorsController(
      MemorySensorStore([
        Sensor(
          name: 'a',
          readings: [Reading(at: pSensorAt, temp: 21, humidity: 45)],
        ),
      ]),
    );
    await vSensors.load();
    await vSensors.attachProbes(
      MemoryProbeStore(
        ProbeLog({
          'clim:10.0.0.5': [ProbeReading(at: pProbeAt, temp: 17.5)],
        }),
      ),
      () => const {'clim:10.0.0.5': 'Clim salon'},
    );
    final vController = HouseController(MemoryHouseStore(vHouse));
    await vController.load();

    return (vSensors, vController);
  }

  test('le contrôleur remplace les capteurs figés par la clim de la pièce', () async {
    final (vSensors, vHouseController) = await setup(
      vNow.subtract(const Duration(days: 2)),
      vNow.subtract(const Duration(minutes: 5)),
    );

    final vLive = vSensors.live(vHouseController.house, vNow);

    expect(vLive.rooms, {'salon'});
    expect(vLive.sensors.single.last!.temp, 17.5);
  });

  testWidgets('l\'écran des pièces montre la température de la clim et le dit', (pTester) async {
    final (vSensors, vHouseController) = await setup(
      vNow.subtract(const Duration(days: 2)),
      vNow.subtract(const Duration(minutes: 5)),
    );
    await pTester.pumpWidget(
      localized(RoomsScreen(sensors: vSensors, house: vHouseController, clock: () => vNow)),
    );
    await pTester.pumpAndSettle();

    expect(find.byKey(const Key('via-clim-Salon')), findsOneWidget);
    expect(find.textContaining('17,5'), findsWidgets);
  });

  testWidgets('un capteur frais : pas de mention de la clim', (pTester) async {
    final (vSensors, vHouseController) = await setup(
      vNow.subtract(const Duration(minutes: 10)),
      vNow.subtract(const Duration(minutes: 5)),
    );
    await pTester.pumpWidget(
      localized(RoomsScreen(sensors: vSensors, house: vHouseController, clock: () => vNow)),
    );
    await pTester.pumpAndSettle();

    expect(find.byKey(const Key('via-clim-Salon')), findsNothing);
  });

  testWidgets('sans clim, une pièce aux capteurs figés porte la pastille Figé', (pTester) async {
    final vSensors = SensorsController(
      MemorySensorStore([
        Sensor(
          name: 'a',
          readings: [Reading(at: vNow.subtract(const Duration(days: 2)), temp: 21, humidity: 45)],
        ),
      ]),
    );
    await vSensors.load();
    final vController = HouseController(MemoryHouseStore(vHouse));
    await vController.load();

    await pTester.pumpWidget(
      localized(RoomsScreen(sensors: vSensors, house: vController, clock: () => vNow)),
    );
    await pTester.pumpAndSettle();

    expect(find.byKey(const Key('frozen-Salon')), findsOneWidget);
    expect(find.byKey(const Key('via-clim-Salon')), findsNothing);
  });
}
