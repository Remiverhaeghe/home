import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/heat_field.dart';
import 'package:home/logic/house.dart';
import 'package:home/logic/house_plan.dart';
import 'package:home/logic/plan_devices.dart';
import 'package:home/logic/reading.dart';
import 'package:home/state/house_plan_controller.dart';
import 'package:home/storage/house_plan_store.dart';
import 'package:home/ui/dashboard_plan_block.dart';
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
      readings: [Reading(at: vNow, temp: 22, humidity: 50)],
    ),
    Sensor(
      name: 'b',
      readings: [Reading(at: vNow, temp: 16.5, humidity: 55)],
    ),
  ];

  testWidgets('la carte montre les pièces, la légende et la phrase des courbes', (pTester) async {
    var vTaps = 0;
    await pTester.pumpWidget(
      localized(
        Scaffold(
          body: PlanHeatMap(
            plan: vPlan,
            floor: 0,
            points: const [
              HeatPoint(x: 3000, y: 2000, temp: 22, room: 'Salon'),
              HeatPoint(x: 8000, y: 2000, temp: 16.5, room: 'Chambre'),
            ],
            temps: const {'Salon': 22, 'Chambre': 16.5},
            sources: const [HeatSource(x: 3000, y: 3000)],
            onTap: () => vTaps++,
          ),
        ),
      ),
    );

    expect(find.byKey(const Key('heat-map')), findsOneWidget);
    // Le dessin est découpé au cadre : les voisines estompées ne débordent pas sur l'écran
    expect(find.byKey(const Key('heat-map')), paints..clipRect());
    expect(find.byKey(const Key('heat-map-legend')), findsOneWidget);
    expect(find.text('Salon\n22,0 °C'), findsOneWidget);
    expect(find.text('Chambre\n16,5 °C'), findsOneWidget);
    expect(find.textContaining('demi-degrés'), findsOneWidget);
    expect(find.bySemanticsLabel("Carte de chaleur de l'étage"), findsOneWidget);

    await pTester.tap(find.byKey(const Key('dash-plan-canvas')));
    expect(vTaps, 1);
  });

  testWidgets('une pièce sans température garde son nom seul, un étage vide ne montre rien', (
    pTester,
  ) async {
    await pTester.pumpWidget(
      localized(
        const Scaffold(
          body: Column(
            children: [
              PlanHeatMap(
                plan: vPlan,
                floor: 0,
                points: [HeatPoint(x: 3000, y: 2000, temp: 22, room: 'Salon')],
                temps: {'Salon': 22},
              ),
              PlanHeatMap(plan: vPlan, floor: 3, points: [], temps: {}),
            ],
          ),
        ),
      ),
    );

    expect(find.text('Chambre'), findsOneWidget);
    expect(find.byKey(const Key('heat-map')), findsOneWidget);
  });

  testWidgets('l\'accueil passe au champ de chaleur dès deux capteurs posés sur l\'étage', (
    pTester,
  ) async {
    final vController = HousePlanController(MemoryHousePlanStore(vPlan));
    await vController.load(seed: vHouse);
    await pTester.pumpWidget(
      localized(
        Scaffold(
          body: ListView(
            children: [
              DashboardPlanBlock(plan: vController, sensors: vSensors, house: vHouse, onOpen: null),
            ],
          ),
        ),
      ),
    );

    expect(find.byKey(const Key('heat-map')), findsOneWidget);
    expect(find.text('Salon\n22,0 °C'), findsOneWidget);
  });

  testWidgets('avec un seul capteur posé, l\'accueil garde le plan en cases', (pTester) async {
    final vOne = HousePlan(rooms: vPlan.rooms, devices: [vPlan.devices.first]);
    final vController = HousePlanController(MemoryHousePlanStore(vOne));
    await vController.load(seed: vHouse);
    await pTester.pumpWidget(
      localized(
        Scaffold(
          body: ListView(
            children: [
              DashboardPlanBlock(plan: vController, sensors: vSensors, house: vHouse, onOpen: null),
            ],
          ),
        ),
      ),
    );

    expect(find.byKey(const Key('heat-map')), findsNothing);
    expect(find.text('Salon\n22,0 °C'), findsOneWidget);
  });

  testWidgets('le poêle allumé devient un foyer du champ de l\'accueil', (pTester) async {
    final vWithStove = HousePlan(
      rooms: vPlan.rooms,
      devices: [
        ...vPlan.devices,
        const PlacedDevice(kind: PlanDeviceKind.stove, ref: 'poele', floor: 0, x: 4000, y: 3000),
      ],
    );
    final vController = HousePlanController(MemoryHousePlanStore(vWithStove));
    await vController.load(seed: vHouse);

    Future<int> sourcesWith(bool pOn) async {
      await pTester.pumpWidget(
        localized(
          Scaffold(
            body: ListView(
              children: [
                DashboardPlanBlock(
                  plan: vController,
                  sensors: vSensors,
                  house: vHouse,
                  onOpen: null,
                  infos: [
                    PlanDeviceInfo(
                      kind: PlanDeviceKind.stove,
                      ref: 'poele',
                      name: 'Poêle',
                      on: pOn,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );

      return pTester.widget<PlanHeatMap>(find.byType(PlanHeatMap)).sources.length;
    }

    expect(await sourcesWith(true), 1);
    expect(await sourcesWith(false), 0);
  });
}
