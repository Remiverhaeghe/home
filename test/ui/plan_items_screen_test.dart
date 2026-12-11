import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/house.dart';
import 'package:home/logic/plan_devices.dart';
import 'package:home/logic/plan_items.dart';
import 'package:home/logic/house_plan.dart';
import 'package:home/state/house_plan_controller.dart';
import 'package:home/storage/house_plan_store.dart';
import 'package:home/ui/house_plan_screen.dart';

import '../support/localized.dart';

void main() {
  const vHouse = House(places: {'a': SensorPlace(room: 'Salon', floor: 0, area: 20)});
  late MemoryHousePlanStore vStore;
  late HousePlanController vController;

  Future<void> open(WidgetTester pTester) async {
    pTester.view.physicalSize = const Size(800, 1800);
    pTester.view.devicePixelRatio = 1;
    addTearDown(pTester.view.reset);
    vStore = MemoryHousePlanStore();
    vController = HousePlanController(vStore);
    await vController.load(seed: vHouse);
    // Le capteur posé au centre de la pièce masquerait les éléments ajoutés au même endroit
    await vController.removeDevice(PlanDeviceKind.sensor, 'a');
    await pTester.pumpWidget(localized(HousePlanScreen(controller: vController, house: vHouse)));
  }

  Future<void> addKind(WidgetTester pTester, PlanItemKind pKind) async {
    await pTester.tap(find.byKey(const Key('plan-add-item')));
    await pTester.pumpAndSettle();
    await pTester.tap(find.byKey(Key('plan-item-kind-${pKind.name}')));
    await pTester.pumpAndSettle();
  }

  testWidgets('ajouter un canapé le pose dans la pièce et l\'enregistre', (pTester) async {
    await open(pTester);

    await addKind(pTester, PlanItemKind.sofa);

    expect(vController.plan.items.single.kind, PlanItemKind.sofa);
    expect(vStore.saved!.items, hasLength(1));
    expect(find.byKey(const Key('plan-item-1')), findsOneWidget);
  });

  testWidgets('une porte se pose contre un mur', (pTester) async {
    await open(pTester);

    await addKind(pTester, PlanItemKind.door);

    final vDoor = vController.plan.items.single;
    expect(vDoor.kind, PlanItemKind.door);
    expect(vDoor.y, 0);
    expect(find.byKey(const Key('plan-item-1')), findsOneWidget);
  });

  testWidgets('la feuille d\'un meuble pivote, change la taille puis le retire', (pTester) async {
    await open(pTester);
    await addKind(pTester, PlanItemKind.rectTable);

    await pTester.tap(find.byKey(const Key('plan-item-1')));
    await pTester.pumpAndSettle();
    await pTester.tap(find.byKey(const Key('plan-item-rotate')));
    await pTester.pumpAndSettle();
    expect(vController.plan.items.single.rotation, 90);

    await pTester.enterText(find.byKey(const Key('plan-item-width')), '2,4');
    await pTester.enterText(find.byKey(const Key('plan-item-label')), 'Table du salon');
    await pTester.tap(find.byKey(const Key('plan-item-save')));
    await pTester.pumpAndSettle();
    expect(vController.plan.items.single.width, 2400);
    expect(vController.plan.items.single.label, 'Table du salon');

    await pTester.tap(find.byKey(const Key('plan-item-1')));
    await pTester.pumpAndSettle();
    await pTester.tap(find.byKey(const Key('plan-item-remove')));
    await pTester.pumpAndSettle();
    expect(vController.plan.items, isEmpty);
  });

  testWidgets('une taille hors limites est refusée avec un message', (pTester) async {
    await open(pTester);
    await addKind(pTester, PlanItemKind.chair);

    await pTester.tap(find.byKey(const Key('plan-item-1')));
    await pTester.pumpAndSettle();
    await pTester.enterText(find.byKey(const Key('plan-item-width')), '0,01');
    await pTester.tap(find.byKey(const Key('plan-item-save')));
    await pTester.pump();

    expect(vController.plan.items.single.width, 450);
    expect(find.byType(SnackBar), findsOneWidget);
  });

  testWidgets('glisser un meuble le déplace', (pTester) async {
    await open(pTester);
    await addKind(pTester, PlanItemKind.chair);
    final vBefore = vController.plan.items.single.x;

    final vGesture = await pTester.startGesture(
      pTester.getCenter(find.byKey(const Key('plan-item-1'))),
    );
    await vGesture.moveBy(const Offset(40, 0));
    await vGesture.moveBy(const Offset(40, 0));
    await vGesture.up();
    await pTester.pumpAndSettle();

    expect(vController.plan.items.single.x, greaterThan(vBefore));
  });

  testWidgets('dupliquer un meuble en ajoute un second', (pTester) async {
    await open(pTester);
    await addKind(pTester, PlanItemKind.chair);

    await pTester.tap(find.byKey(const Key('plan-item-1')));
    await pTester.pumpAndSettle();
    await pTester.tap(find.byKey(const Key('plan-item-duplicate')));
    await pTester.pumpAndSettle();

    expect(vController.plan.items, hasLength(2));
    expect(vController.plan.items.last.kind, PlanItemKind.chair);
  });

  testWidgets('la fiche d\'une pièce ajoute un meuble dans cette pièce', (pTester) async {
    await open(pTester);

    await pTester.tap(find.byKey(const Key('plan-zone-Salon-0')));
    await pTester.pumpAndSettle();
    await pTester.ensureVisible(find.byKey(const Key('plan-add-item-room')));
    await pTester.tap(find.byKey(const Key('plan-add-item-room')));
    await pTester.pumpAndSettle();
    await pTester.tap(find.byKey(const Key('plan-item-kind-bed')));
    await pTester.pumpAndSettle();

    expect(vController.plan.items.single.kind, PlanItemKind.bed);
    expect(vController.plan.itemsIn('Salon'), hasLength(1));
  });
}
