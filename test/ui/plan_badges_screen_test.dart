import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/house.dart';
import 'package:home/logic/plan_badges.dart';
import 'package:home/state/house_plan_controller.dart';
import 'package:home/storage/house_plan_store.dart';
import 'package:home/ui/house_plan_screen.dart';

import '../support/localized.dart';

void main() {
  const vHouse = House(places: {'a': SensorPlace(room: 'Salon', floor: 0, area: 20)});

  Future<void> open(WidgetTester pTester, Map<String, PlanBadge> Function()? pBadges) async {
    pTester.view.physicalSize = const Size(800, 1800);
    pTester.view.devicePixelRatio = 1;
    addTearDown(pTester.view.reset);
    final vController = HousePlanController(MemoryHousePlanStore());
    await vController.load(seed: vHouse);
    await pTester.pumpWidget(
      localized(HousePlanScreen(controller: vController, house: vHouse, badges: pBadges)),
    );
  }

  testWidgets('le plan complet pose la pastille de la pièce', (pTester) async {
    await open(pTester, () => {'Salon': PlanBadge.veluxRain});

    expect(find.byKey(const Key('plan-badge-Salon')), findsOneWidget);
    expect(find.bySemanticsLabel('Salon : Velux ouvert sous la pluie'), findsOneWidget);
  });

  testWidgets('sans pastille calculée, rien ne s\'affiche', (pTester) async {
    await open(pTester, () => const {});
    expect(find.byKey(const Key('plan-badge-Salon')), findsNothing);

    await open(pTester, null);
    expect(find.byKey(const Key('plan-badge-Salon')), findsNothing);
  });
}
