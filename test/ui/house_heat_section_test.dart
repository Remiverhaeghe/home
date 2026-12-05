import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/house.dart';
import 'package:home/logic/house_plan.dart';
import 'package:home/logic/plan_devices.dart';
import 'package:home/logic/reading.dart';
import 'package:home/state/house_plan_controller.dart';
import 'package:home/storage/house_plan_store.dart';
import 'package:home/ui/house_heat_section.dart';
import 'package:home/ui/plan_heat_map.dart';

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
      PlanRoom(name: 'Combles', floor: 1, zones: [PlanZone(x: 0, y: 0, width: 5000, depth: 4000)]),
    ],
    devices: [
      PlacedDevice(kind: PlanDeviceKind.sensor, ref: 'a', floor: 0, x: 3000, y: 2000),
      PlacedDevice(kind: PlanDeviceKind.sensor, ref: 'b', floor: 0, x: 8000, y: 2000),
    ],
  );
  const vHouse = House(
    places: {
      'a': SensorPlace(room: 'Salon', floor: 0),
      'b': SensorPlace(room: 'Chambre', floor: 0),
    },
  );
  final vNow = DateTime(2026, 12, 5, 18);
  final vSensors = [
    Sensor(
      name: 'a',
      readings: [
        Reading(at: vNow.subtract(const Duration(hours: 10)), temp: 18, humidity: 50),
        Reading(at: vNow.subtract(const Duration(hours: 2)), temp: 19, humidity: 50),
        Reading(at: vNow, temp: 22, humidity: 50),
      ],
    ),
    Sensor(
      name: 'b',
      readings: [Reading(at: vNow, temp: 16.5, humidity: 55)],
    ),
  ];

  Future<void> open(WidgetTester pTester, {List<PlanDeviceInfo> Function()? infos}) async {
    pTester.view.physicalSize = const Size(1080, 3000);
    pTester.view.devicePixelRatio = 3;
    addTearDown(pTester.view.reset);
    final vController = HousePlanController(MemoryHousePlanStore(vPlan));
    await vController.load();
    await pTester.pumpWidget(
      localized(
        Scaffold(
          body: SingleChildScrollView(
            child: HouseHeatSection(
              plan: vController,
              sensors: vSensors,
              house: vHouse,
              infos: infos,
              clock: () => vNow,
            ),
          ),
        ),
      ),
    );
    await pTester.pumpAndSettle();
  }

  testWidgets('au départ, le champ montre l\'instant présent', (pTester) async {
    await open(pTester);

    expect(find.byType(PlanHeatMap), findsOneWidget);
    expect(find.text('Maintenant'), findsOneWidget);
    expect(find.textContaining('22,0'), findsOneWidget);
  });

  testWidgets('le curseur rejoue l\'heure choisie avec les relevés d\'alors', (pTester) async {
    await open(pTester);

    final vSlider = pTester.widget<Slider>(find.byKey(const Key('house-heat-slider')));
    vSlider.onChanged!(vSlider.max - 4);
    await pTester.pumpAndSettle();

    expect(find.text('Relevés de 16:00'), findsOneWidget);
    expect(find.textContaining('19,0'), findsOneWidget);
    expect(find.textContaining('22,0'), findsNothing);
  });

  testWidgets('sans relevé à l\'heure choisie, la carte laisse place à une phrase', (
    pTester,
  ) async {
    await open(pTester);

    final vSlider = pTester.widget<Slider>(find.byKey(const Key('house-heat-slider')));
    vSlider.onChanged!(0);
    await pTester.pumpAndSettle();

    expect(find.byKey(const Key('house-heat-empty')), findsOneWidget);
    expect(find.byType(PlanHeatMap), findsNothing);
  });

  testWidgets('un autre étage se choisit par ses pastilles', (pTester) async {
    await open(pTester);

    await pTester.tap(find.byKey(const Key('house-heat-floor-1')));
    await pTester.pumpAndSettle();

    expect(find.byKey(const Key('house-heat-empty')), findsOneWidget);
  });

  testWidgets('le poêle allumé chauffe le champ de maintenant, pas celui du passé', (
    pTester,
  ) async {
    final vWithStove = HousePlan(
      rooms: vPlan.rooms,
      devices: [
        ...vPlan.devices,
        const PlacedDevice(kind: PlanDeviceKind.stove, ref: 'poele', floor: 0, x: 4000, y: 3000),
      ],
    );
    pTester.view.physicalSize = const Size(1080, 3000);
    pTester.view.devicePixelRatio = 3;
    addTearDown(pTester.view.reset);
    final vController = HousePlanController(MemoryHousePlanStore(vWithStove));
    await vController.load();
    await pTester.pumpWidget(
      localized(
        Scaffold(
          body: SingleChildScrollView(
            child: HouseHeatSection(
              plan: vController,
              sensors: vSensors,
              house: vHouse,
              infos: () => const [
                PlanDeviceInfo(kind: PlanDeviceKind.stove, ref: 'poele', name: 'Poêle', on: true),
              ],
              clock: () => vNow,
            ),
          ),
        ),
      ),
    );
    await pTester.pumpAndSettle();

    expect(pTester.widget<PlanHeatMap>(find.byType(PlanHeatMap)).sources, hasLength(1));

    final vSlider = pTester.widget<Slider>(find.byKey(const Key('house-heat-slider')));
    vSlider.onChanged!(vSlider.max - 4);
    await pTester.pumpAndSettle();

    expect(pTester.widget<PlanHeatMap>(find.byType(PlanHeatMap)).sources, isEmpty);
  });
}
