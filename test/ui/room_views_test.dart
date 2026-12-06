import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/house.dart';
import 'package:home/logic/house_plan.dart';
import 'package:home/logic/plan_devices.dart';
import 'package:home/logic/reading.dart';
import 'package:home/state/house_controller.dart';
import 'package:home/state/house_plan_controller.dart';
import 'package:home/state/sensors_controller.dart';
import 'package:home/storage/house_plan_store.dart';
import 'package:home/storage/house_store.dart';
import 'package:home/storage/sensor_store.dart';
import 'package:home/ui/plan_heat_map.dart';
import 'package:home/ui/room_sheet_screen.dart';
import 'package:home/ui/room_views.dart';

import '../support/localized.dart';

void main() {
  const vPlan = HousePlan(
    rooms: [
      PlanRoom(name: 'Salon', floor: 0, zones: [PlanZone(x: 0, y: 0, width: 6000, depth: 4000)]),
      PlanRoom(
        name: 'Chambre',
        floor: 0,
        zones: [PlanZone(x: 6000, y: 0, width: 4000, depth: 4000)],
      ),
    ],
    devices: [
      PlacedDevice(kind: PlanDeviceKind.sensor, ref: 'a', floor: 0, x: 3000, y: 2000),
      PlacedDevice(kind: PlanDeviceKind.sensor, ref: 'b', floor: 0, x: 8000, y: 2000),
      PlacedDevice(kind: PlanDeviceKind.stove, ref: 'poele', floor: 0, x: 5000, y: 3000),
    ],
  );
  const vHouse = House(
    places: {
      'a': SensorPlace(room: 'Salon', floor: 0, area: 24, ceiling: 2.4),
      'b': SensorPlace(room: 'Chambre', floor: 0),
    },
  );
  final vNow = DateTime(2026, 12, 5, 18);
  final vSensors = [
    Sensor(
      name: 'a',
      readings: [Reading(at: vNow, temp: 21, humidity: 50)],
    ),
    Sensor(
      name: 'b',
      readings: [Reading(at: vNow, temp: 16.5, humidity: 55)],
    ),
  ];

  Future<void> show(WidgetTester pTester, Widget pChild) async {
    pTester.view.physicalSize = const Size(1080, 3000);
    pTester.view.devicePixelRatio = 3;
    addTearDown(pTester.view.reset);
    await pTester.pumpWidget(localized(Scaffold(body: SingleChildScrollView(child: pChild))));
    await pTester.pumpAndSettle();
  }

  testWidgets('la pièce se voit de dessus et de côté sur le même écran', (pTester) async {
    await show(
      pTester,
      RoomViews(plan: vPlan, room: 'Salon', sensors: vSensors, house: vHouse, ceiling: 2.4),
    );

    expect(find.text('Vue de dessus'), findsOneWidget);
    expect(find.text('Vue de côté'), findsOneWidget);
    expect(find.byKey(const Key('heat-map')), findsOneWidget);
    expect(find.byKey(const Key('room-side')), findsOneWidget);
    expect(find.text('Largeur 6,0 m'), findsOneWidget);
    expect(find.text('Hauteur 2,4 m'), findsOneWidget);
    expect(find.byKey(const Key('room-views-assumed')), findsNothing);
    expect(find.text('Pièce en trois dimensions'), findsOneWidget);
    expect(find.byKey(const Key('room-3d')), findsOneWidget);
  });

  testWidgets('la vue de dessus se resserre sur la pièce et laisse les voisines de côté', (
    pTester,
  ) async {
    await show(
      pTester,
      RoomViews(plan: vPlan, room: 'Salon', sensors: vSensors, house: vHouse, ceiling: 2.4),
    );

    expect(find.textContaining('Salon'), findsOneWidget);
    expect(find.textContaining('Chambre'), findsNothing);
  });

  testWidgets('sans hauteur saisie, la coupe prend 2,5 m et le dit', (pTester) async {
    await show(pTester, RoomViews(plan: vPlan, room: 'Salon', sensors: vSensors, house: vHouse));

    expect(find.byKey(const Key('room-views-assumed')), findsOneWidget);
    expect(find.text('Hauteur 2,5 m'), findsOneWidget);
  });

  testWidgets('le poêle allumé entre dans la vue de dessus', (pTester) async {
    await show(
      pTester,
      RoomViews(
        plan: vPlan,
        room: 'Salon',
        sensors: vSensors,
        house: vHouse,
        infos: const [
          PlanDeviceInfo(kind: PlanDeviceKind.stove, ref: 'poele', name: 'Poêle', on: true),
        ],
      ),
    );

    expect(pTester.widget<PlanHeatMap>(find.byType(PlanHeatMap)).sources, hasLength(1));
  });

  testWidgets('une pièce absente du plan, ou sans mesure, ne montre rien', (pTester) async {
    await show(
      pTester,
      Column(
        children: [
          RoomViews(plan: vPlan, room: 'Cave', sensors: vSensors, house: vHouse),
          const RoomViews(plan: vPlan, room: 'Salon', sensors: [], house: vHouse),
        ],
      ),
    );

    expect(find.byKey(const Key('room-views')), findsNothing);
  });

  testWidgets('la fiche de la pièce les montre quand le plan est connu', (pTester) async {
    final vSensorsController = SensorsController(MemorySensorStore(vSensors));
    await vSensorsController.load();
    final vHouseController = HouseController(MemoryHouseStore(vHouse));
    await vHouseController.load();
    final vPlanController = HousePlanController(MemoryHousePlanStore(vPlan));
    await vPlanController.load();
    pTester.view.physicalSize = const Size(1080, 4000);
    pTester.view.devicePixelRatio = 3;
    addTearDown(pTester.view.reset);

    await pTester.pumpWidget(
      localized(
        RoomSheetScreen(
          room: 'Salon',
          sensors: vSensorsController,
          house: vHouseController,
          plan: vPlanController,
          clock: () => vNow,
        ),
      ),
    );
    await pTester.pumpAndSettle();

    expect(find.byKey(const Key('room-views')), findsOneWidget);

    await pTester.pumpWidget(
      localized(
        RoomSheetScreen(
          room: 'Salon',
          sensors: vSensorsController,
          house: vHouseController,
          clock: () => vNow,
        ),
      ),
    );
    await pTester.pumpAndSettle();

    expect(find.byKey(const Key('room-views')), findsNothing);
  });
}
