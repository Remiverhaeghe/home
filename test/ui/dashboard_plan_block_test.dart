import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/house.dart';
import 'package:home/logic/plan_badges.dart';
import 'package:home/logic/reading.dart';
import 'package:home/state/house_plan_controller.dart';
import 'package:home/storage/house_plan_store.dart';
import 'package:home/ui/dashboard_plan_block.dart';

import '../support/localized.dart';

void main() {
  final vNow = DateTime(2026, 12, 4, 12);
  const vHouse = House(
    places: {
      'a': SensorPlace(room: 'Salon', floor: 0, area: 20),
      'b': SensorPlace(room: 'Chambre', floor: 1, area: 12),
    },
  );
  final vSensors = [
    Sensor(
      name: 'a',
      readings: [Reading(at: vNow.subtract(const Duration(minutes: 5)), temp: 21.5, humidity: 50)],
    ),
  ];

  Future<HousePlanController> controller() async {
    final vController = HousePlanController(MemoryHousePlanStore());
    await vController.load(seed: vHouse);

    return vController;
  }

  testWidgets('le plan en petit montre la température de la pièce et s\'ouvre d\'un toucher', (
    pTester,
  ) async {
    var vOpened = 0;
    await pTester.pumpWidget(
      localized(
        Scaffold(
          body: ListView(
            children: [
              DashboardPlanBlock(
                plan: await controller(),
                sensors: vSensors,
                house: vHouse,
                onOpen: (_) => vOpened++,
              ),
            ],
          ),
        ),
      ),
    );

    expect(find.byKey(const Key('dash-plan')), findsOneWidget);
    expect(find.text('Salon\n21,5 °C'), findsOneWidget);

    await pTester.tap(find.byKey(const Key('dash-plan-canvas')));
    expect(vOpened, 1);
  });

  testWidgets('une pastille d\'alerte se pose sur la pièce concernée, avec son texte', (
    pTester,
  ) async {
    await pTester.pumpWidget(
      localized(
        Scaffold(
          body: ListView(
            children: [
              DashboardPlanBlock(
                plan: await controller(),
                sensors: vSensors,
                house: vHouse,
                onOpen: null,
                badges: const {'Salon': PlanBadge.frost},
              ),
            ],
          ),
        ),
      ),
    );

    expect(find.byKey(const Key('plan-badge-Salon')), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (pWidget) => pWidget is Semantics && pWidget.properties.label == 'Salon : risque de gel',
      ),
      findsOneWidget,
    );
  });

  testWidgets('sans alerte, aucune pastille', (pTester) async {
    await pTester.pumpWidget(
      localized(
        Scaffold(
          body: ListView(
            children: [
              DashboardPlanBlock(
                plan: await controller(),
                sensors: vSensors,
                house: vHouse,
                onOpen: null,
              ),
            ],
          ),
        ),
      ),
    );

    expect(find.byKey(const Key('plan-badge-Salon')), findsNothing);
  });

  testWidgets('les étages se choisissent par des puces', (pTester) async {
    await pTester.pumpWidget(
      localized(
        Scaffold(
          body: ListView(
            children: [
              DashboardPlanBlock(
                plan: await controller(),
                sensors: vSensors,
                house: vHouse,
                onOpen: null,
              ),
            ],
          ),
        ),
      ),
    );

    expect(find.text('Salon\n21,5 °C'), findsOneWidget);
    expect(find.text('Chambre'), findsNothing);

    await pTester.tap(find.byKey(const Key('dash-plan-floor-1')));
    await pTester.pumpAndSettle();

    expect(find.text('Chambre'), findsOneWidget);
    expect(find.text('Salon\n21,5 °C'), findsNothing);
  });

  testWidgets('sans plan, le bloc ne montre rien', (pTester) async {
    await pTester.pumpWidget(
      localized(
        Scaffold(
          body: DashboardPlanBlock(plan: null, sensors: vSensors, house: vHouse, onOpen: null),
        ),
      ),
    );

    expect(find.byKey(const Key('dash-plan')), findsNothing);
  });
}
