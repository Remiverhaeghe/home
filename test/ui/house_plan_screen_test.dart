import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/house.dart';
import 'package:home/logic/house_plan.dart';
import 'package:home/logic/plan_devices.dart';
import 'package:home/state/house_plan_controller.dart';
import 'package:home/storage/house_plan_store.dart';
import 'package:home/ui/house_plan_screen.dart';

import '../support/localized.dart';

void main() {
  const vHouse = House(
    places: {
      'a': SensorPlace(room: 'Salon', floor: 0, area: 20),
      'b': SensorPlace(room: 'Chambre', floor: 1, area: 12),
    },
  );
  late MemoryHousePlanStore vStore;
  late HousePlanController vController;

  const vInfos = [
    PlanDeviceInfo(
      kind: PlanDeviceKind.sensor,
      ref: 'a',
      name: 'Capteur salon',
      temp: 20.5,
      humidity: 48,
    ),
    PlanDeviceInfo(
      kind: PlanDeviceKind.clim,
      ref: '10.0.0.5',
      name: 'Clim nord',
      on: true,
      target: 21,
    ),
    PlanDeviceInfo(kind: PlanDeviceKind.stove, ref: 'poele', name: 'Poêle'),
  ];

  Future<void> open(WidgetTester pTester, {House pSeed = vHouse}) async {
    pTester.view.physicalSize = const Size(800, 1800);
    pTester.view.devicePixelRatio = 1;
    addTearDown(pTester.view.reset);
    vStore = MemoryHousePlanStore();
    vController = HousePlanController(vStore);
    await vController.load(seed: pSeed);
    await pTester.pumpWidget(
      localized(HousePlanScreen(controller: vController, house: pSeed, devices: () => vInfos)),
    );
  }

  testWidgets('sans pièce, l\'écran propose d\'en ajouter', (pTester) async {
    await open(pTester, pSeed: const House());

    expect(find.text('Aucune pièce sur le plan.'), findsOneWidget);
  });

  testWidgets('les pièces saisies apparaissent, un étage à la fois', (pTester) async {
    await open(pTester);

    expect(find.text('Salon'), findsWidgets);
    expect(find.byKey(const Key('plan-floor-0')), findsOneWidget);
    expect(find.byKey(const Key('plan-floor-1')), findsOneWidget);

    await pTester.tap(find.byKey(const Key('plan-floor-1')));
    await pTester.pump();

    expect(find.text('Chambre'), findsWidgets);
  });

  testWidgets('ajouter une pièce', (pTester) async {
    await open(pTester);

    await pTester.tap(find.byKey(const Key('plan-add-room')));
    await pTester.pumpAndSettle();
    await pTester.enterText(find.byKey(const Key('plan-room-name')), 'Cuisine');
    await pTester.enterText(find.byKey(const Key('plan-room-width')), '3,5');
    await pTester.pump();
    await pTester.tap(find.byKey(const Key('plan-dialog-save')));
    await pTester.pumpAndSettle();

    final vRoom = vController.plan.roomNamed('Cuisine')!;
    expect(vRoom.zones.single.width, 3500);
    expect(vStore.saved!.roomNamed('Cuisine'), isNotNull);
  });

  testWidgets('un nom déjà pris est refusé avec un message', (pTester) async {
    await open(pTester);

    await pTester.tap(find.byKey(const Key('plan-add-room')));
    await pTester.pumpAndSettle();
    await pTester.enterText(find.byKey(const Key('plan-room-name')), 'salon');
    await pTester.pump();
    await pTester.tap(find.byKey(const Key('plan-dialog-save')));
    await pTester.pumpAndSettle();

    expect(find.text('Ce nom est déjà pris.'), findsOneWidget);
  });

  testWidgets('glisser une pièce la déplace', (pTester) async {
    await open(pTester);
    final vBefore = vController.plan.roomNamed('Salon')!.left;

    final vGesture = await pTester.startGesture(
      pTester.getCenter(find.byKey(const Key('plan-zone-Salon-0'))),
    );
    // Le glisser ne démarre qu'après deux fois la tolérance du toucher : le déplacement compte
    // à partir de là.
    await vGesture.moveBy(const Offset(60, 0));
    await pTester.pump();
    await vGesture.moveBy(const Offset(60, 0));
    await pTester.pump();
    await vGesture.moveBy(const Offset(60, 0));
    await pTester.pump();
    await vGesture.up();
    await pTester.pumpAndSettle();

    expect(vController.plan.roomNamed('Salon')!.left, isNot(vBefore));
  });

  testWidgets('la feuille d\'une pièce renomme, ajoute une zone et supprime', (pTester) async {
    await open(pTester);

    await pTester.tap(find.byKey(const Key('plan-zone-Salon-0')));
    await pTester.pumpAndSettle();
    await pTester.tap(find.byKey(const Key('plan-add-zone')));
    await pTester.pumpAndSettle();
    await pTester.tap(find.byKey(const Key('plan-dialog-save')));
    await pTester.pumpAndSettle();
    expect(vController.plan.roomNamed('Salon')!.zones.length, 2);

    await pTester.tap(find.byKey(const Key('plan-zone-delete-1')));
    await pTester.pumpAndSettle();
    expect(vController.plan.roomNamed('Salon')!.zones.length, 1);

    await pTester.tap(find.byKey(const Key('plan-rename')));
    await pTester.pumpAndSettle();
    await pTester.enterText(find.byKey(const Key('plan-rename-field')), 'Séjour');
    await pTester.tap(find.byKey(const Key('plan-dialog-save')));
    await pTester.pumpAndSettle();
    expect(vController.plan.roomNamed('Séjour'), isNotNull);

    await pTester.tap(find.byKey(const Key('plan-zone-Séjour-0')));
    await pTester.pumpAndSettle();
    await pTester.tap(find.byKey(const Key('plan-delete-room')));
    await pTester.pumpAndSettle();
    await pTester.tap(find.byKey(const Key('plan-confirm')));
    await pTester.pumpAndSettle();
    expect(vController.plan.roomNamed('Séjour'), isNull);
  });

  testWidgets('repartir de mes pièces remplace le plan', (pTester) async {
    await open(pTester);
    await vController.removeRoom('Salon');
    await pTester.pump();

    await pTester.tap(find.byKey(const Key('plan-reset')));
    await pTester.pumpAndSettle();
    await pTester.tap(find.byKey(const Key('plan-confirm')));
    await pTester.pumpAndSettle();

    expect(vController.plan.roomNamed('Salon'), isNotNull);
  });

  testWidgets('le capteur de la pièce est déjà posé, on peut y poser une clim', (pTester) async {
    await open(pTester);
    expect(find.byKey(const Key('plan-device-sensor-a')), findsOneWidget);

    await pTester.tapAt(
      pTester.getTopLeft(find.byKey(const Key('plan-zone-Salon-0'))) + const Offset(8, 8),
    );
    await pTester.pumpAndSettle();
    expect(find.text('Capteur salon'), findsWidgets);

    await pTester.tap(find.byKey(const Key('plan-place-device')));
    await pTester.pumpAndSettle();
    expect(find.byKey(const Key('plan-pick-sensor-a')), findsNothing);
    await pTester.tap(find.byKey(const Key('plan-pick-clim-10.0.0.5')));
    await pTester.pumpAndSettle();

    expect(vController.plan.deviceOf(PlanDeviceKind.clim, '10.0.0.5'), isNotNull);
    expect(find.text('En marche · consigne 21,0 °C'), findsOneWidget);
  });

  testWidgets('toucher une pastille montre l\'état et permet de la retirer', (pTester) async {
    await open(pTester);

    await pTester.tap(find.byKey(const Key('plan-device-sensor-a')));
    await pTester.pumpAndSettle();
    expect(find.text('20,5 °C · 48 %'), findsOneWidget);

    await pTester.tap(find.byKey(const Key('plan-device-remove')));
    await pTester.pumpAndSettle();

    expect(vController.plan.deviceOf(PlanDeviceKind.sensor, 'a'), isNull);
  });

  testWidgets('glisser une pastille hors de toute pièce est refusé', (pTester) async {
    await open(pTester);
    final vBefore = vController.plan.deviceOf(PlanDeviceKind.sensor, 'a')!;

    final vGesture = await pTester.startGesture(
      pTester.getCenter(find.byKey(const Key('plan-device-sensor-a'))),
    );
    for (var vStep = 0; vStep < 4; vStep++) {
      await vGesture.moveBy(const Offset(0, 120));
      await pTester.pump();
    }
    await vGesture.up();
    await pTester.pumpAndSettle();

    final vAfter = vController.plan.deviceOf(PlanDeviceKind.sensor, 'a')!;
    expect((vAfter.x, vAfter.y), (vBefore.x, vBefore.y));
    expect(find.text('Pose l\'appareil dans une pièce.'), findsOneWidget);
  });
}
