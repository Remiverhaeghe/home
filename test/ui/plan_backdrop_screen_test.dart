import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/house.dart';
import 'package:home/state/house_plan_controller.dart';
import 'package:home/storage/house_plan_store.dart';
import 'package:home/ui/house_plan_screen.dart';

import '../support/localized.dart';

void main() {
  const vHouse = House(places: {'a': SensorPlace(room: 'Salon', floor: 0, area: 20)});
  // Image d'un pixel
  final vPixel = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
  );
  late MemoryHousePlanStore vStore;
  late HousePlanController vController;

  Future<void> open(WidgetTester pTester) async {
    pTester.view.physicalSize = const Size(800, 1800);
    pTester.view.devicePixelRatio = 1;
    addTearDown(pTester.view.reset);
    vStore = MemoryHousePlanStore();
    vController = HousePlanController(vStore);
    await vController.load(seed: vHouse);
    await vController.setBackdrop(Uint8List.fromList(vPixel), 1, floor: 0);
    await pTester.pumpWidget(
      localized(
        HousePlanScreen(controller: vController, house: vHouse, pickImage: () async => null),
      ),
    );
  }

  testWidgets('l\'image de fond se dessine sous les éléments et s\'enregistre', (pTester) async {
    await open(pTester);

    expect(find.byKey(const Key('plan-backdrop-image')), findsOneWidget);
    expect(vStore.backdrop, isNotNull);
    expect(vStore.saved!.backdrop, isNotNull);
  });

  testWidgets('la feuille règle la largeur, recale et retire l\'image', (pTester) async {
    await open(pTester);

    await pTester.tap(find.byKey(const Key('plan-backdrop')));
    await pTester.pumpAndSettle();
    await pTester.enterText(find.byKey(const Key('plan-backdrop-width')), '9,5');
    await pTester.tap(find.byKey(const Key('plan-backdrop-apply')));
    await pTester.pumpAndSettle();
    expect(vController.plan.backdrop!.width, 9500);

    await pTester.tap(find.byKey(const Key('plan-backdrop-fit')));
    await pTester.pumpAndSettle();
    expect(vController.plan.backdrop!.width, vController.plan.roomNamed('Salon')!.right);

    await pTester.tap(find.byKey(const Key('plan-backdrop-remove')));
    await pTester.pumpAndSettle();
    expect(vController.plan.backdrop, isNull);
    expect(vStore.backdrop, isNull);
  });

  testWidgets('une largeur hors limites est refusée', (pTester) async {
    await open(pTester);
    final vBefore = vController.plan.backdrop!.width;

    await pTester.tap(find.byKey(const Key('plan-backdrop')));
    await pTester.pumpAndSettle();
    await pTester.enterText(find.byKey(const Key('plan-backdrop-width')), '0,1');
    await pTester.tap(find.byKey(const Key('plan-backdrop-apply')));
    await pTester.pump();

    expect(vController.plan.backdrop!.width, vBefore);
    expect(find.byType(SnackBar), findsOneWidget);
  });

  testWidgets('le calage laisse glisser l\'image puis se termine', (pTester) async {
    await open(pTester);
    final vBefore = vController.plan.backdrop!.x;

    await pTester.tap(find.byKey(const Key('plan-backdrop')));
    await pTester.pumpAndSettle();
    await pTester.tap(find.byKey(const Key('plan-backdrop-calibrate')));
    await pTester.pumpAndSettle();
    expect(find.byKey(const Key('plan-backdrop-done')), findsOneWidget);

    final vGesture = await pTester.startGesture(
      pTester.getCenter(find.byKey(const Key('plan-backdrop-image'))),
    );
    await vGesture.moveBy(const Offset(40, 0));
    await vGesture.moveBy(const Offset(40, 0));
    await vGesture.up();
    await pTester.pumpAndSettle();
    expect(vController.plan.backdrop!.x, greaterThan(vBefore));

    await pTester.tap(find.byKey(const Key('plan-backdrop-done')));
    await pTester.pumpAndSettle();
    expect(find.byKey(const Key('plan-backdrop-done')), findsNothing);
  });
}
