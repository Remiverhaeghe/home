import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/heat_field.dart';
import 'package:home/logic/house_plan.dart';
import 'package:home/logic/plan_items.dart';
import 'package:home/ui/room_view_3d.dart';

import '../support/localized.dart';

void main() {
  const vSalon = PlanRoom(
    name: 'Salon',
    floor: 0,
    zones: [
      PlanZone(x: 0, y: 0, width: 6000, depth: 4000),
      PlanZone(x: 0, y: 4000, width: 2000, depth: 2000),
    ],
  );
  const vPlan = HousePlan(
    rooms: [
      vSalon,
      PlanRoom(
        name: 'Chambre',
        floor: 0,
        zones: [PlanZone(x: 6000, y: 0, width: 3000, depth: 4000)],
      ),
    ],
  );
  const vField = HeatField(
    plan: vPlan,
    floor: 0,
    points: [
      HeatPoint(x: 3000, y: 2000, temp: 21, room: 'Salon'),
      HeatPoint(x: 7500, y: 2000, temp: 16, room: 'Chambre'),
    ],
    sources: [HeatSource(x: 5000, y: 3000)],
  );

  Future<void> show(WidgetTester pTester, {double spread = 0.7}) => pTester.pumpWidget(
    localized(
      Scaffold(
        body: RoomView3d(field: vField, room: vSalon, ceiling: 2.5, spread: spread),
      ),
    ),
  );

  testWidgets('la pièce se dessine et dit comment la tourner', (pTester) async {
    await show(pTester);

    expect(find.byKey(const Key('room-3d')), findsOneWidget);
    expect(find.text('Fais glisser le doigt pour tourner la pièce.'), findsOneWidget);
    expect(find.byKey(const Key('room-3d-reset')), findsNothing);
  });

  testWidgets('un glissement tourne la pièce, « Remettre » la ramène', (pTester) async {
    await show(pTester);

    await pTester.drag(find.byKey(const Key('room-3d')), const Offset(80, 20));
    await pTester.pump();

    expect(find.byKey(const Key('room-3d-reset')), findsOneWidget);

    await pTester.tap(find.byKey(const Key('room-3d-reset')));
    await pTester.pump();

    expect(find.byKey(const Key('room-3d-reset')), findsNothing);
  });

  testWidgets('sans écart de hauteur, la pièce se dessine aussi, de tous les côtés', (
    pTester,
  ) async {
    await show(pTester, spread: 0);

    for (final vDx in [150.0, -150.0, 300.0]) {
      await pTester.drag(find.byKey(const Key('room-3d')), Offset(vDx, 40));
      await pTester.pump();
    }

    expect(pTester.takeException(), isNull);
    expect(find.byKey(const Key('room-3d')), findsOneWidget);
  });

  testWidgets('les meubles et les ouvertures se dessinent sans erreur et suivent la rotation', (
    pTester,
  ) async {
    const vItems = [
      PlanItem(id: 1, kind: PlanItemKind.sofa, floor: 0, x: 2000, y: 1500, width: 2000, depth: 900),
      PlanItem(
        id: 2,
        kind: PlanItemKind.airConditioner,
        floor: 0,
        x: 3000,
        y: 100,
        width: 900,
        depth: 250,
      ),
      PlanItem(
        id: 3,
        kind: PlanItemKind.window,
        floor: 0,
        x: 4000,
        y: 0,
        width: 1200,
        depth: planOpeningDepth,
      ),
    ];
    await pTester.pumpWidget(
      localized(
        const Scaffold(
          body: RoomView3d(field: vField, room: vSalon, ceiling: 2.5, items: vItems),
        ),
      ),
    );
    await pTester.drag(find.byKey(const Key('room-3d')), const Offset(60, 20));
    await pTester.pump();

    expect(find.byKey(const Key('room-3d')), findsOneWidget);
    expect(pTester.takeException(), isNull);
  });
}
