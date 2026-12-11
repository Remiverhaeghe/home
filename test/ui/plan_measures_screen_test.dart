import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/house.dart';
import 'package:home/state/house_plan_controller.dart';
import 'package:home/storage/house_plan_store.dart';
import 'package:home/ui/plan_measures_screen.dart';

import '../support/localized.dart';

void main() {
  const vHouse = House(places: {'a': SensorPlace(room: 'Salon', floor: 0, area: 20)});
  final vPixel = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
  );
  late HousePlanController vController;

  Future<void> open(WidgetTester pTester, {bool pBackdrop = false}) async {
    pTester.view.physicalSize = const Size(800, 1800);
    pTester.view.devicePixelRatio = 1;
    addTearDown(pTester.view.reset);
    vController = HousePlanController(MemoryHousePlanStore());
    await vController.load(seed: vHouse);
    if (pBackdrop) {
      await vController.setBackdrop(Uint8List.fromList(vPixel), 1, floor: 0);
    }
    await pTester.pumpWidget(
      localized(PlanMeasuresScreen(controller: vController, floor: 0)),
    );
  }

  testWidgets('affiche la surface et change les dimensions d\'une zone', (pTester) async {
    await open(pTester);
    expect(find.byKey(const Key('plan-measures-total')), findsOneWidget);

    await pTester.enterText(find.byKey(const Key('plan-measure-width-Salon-0')), '5,5');
    await pTester.enterText(find.byKey(const Key('plan-measure-depth-Salon-0')), '3');
    await pTester.tap(find.byKey(const Key('plan-measure-apply-Salon-0')));
    await pTester.pumpAndSettle();

    final vZone = vController.plan.roomNamed('Salon')!.zones.first;
    expect(vZone.width, 5500);
    expect(vZone.depth, 3000);
    expect(find.text('Surface de l\'étage : 16.5 m²'), findsOneWidget);
  });

  testWidgets('une valeur illisible est refusée', (pTester) async {
    await open(pTester);
    final vBefore = vController.plan.roomNamed('Salon')!.zones.first.width;

    await pTester.enterText(find.byKey(const Key('plan-measure-width-Salon-0')), 'abc');
    await pTester.tap(find.byKey(const Key('plan-measure-apply-Salon-0')));
    await pTester.pump();

    expect(vController.plan.roomNamed('Salon')!.zones.first.width, vBefore);
    expect(find.byType(SnackBar), findsOneWidget);
  });

  testWidgets('l\'image de fond apparaît en filigrane dans l\'aperçu', (pTester) async {
    await open(pTester, pBackdrop: true);

    expect(find.byKey(const Key('plan-measures-backdrop')), findsOneWidget);
  });
}
