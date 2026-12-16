import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/house.dart';
import 'package:home/logic/house_plan.dart';
import 'package:home/logic/plan_devices.dart';
import 'package:home/logic/ac_units.dart';
import 'package:home/logic/relay.dart';
import 'package:home/state/ac_controller.dart';
import 'package:home/state/house_plan_controller.dart';
import 'package:home/state/relay_controller.dart';
import 'package:home/storage/ac_store.dart';
import 'package:home/storage/relay_store.dart';
import 'package:home/ui/debounced_setpoint.dart';
import 'package:home/state/plan_devices.dart';
import 'package:home/storage/house_plan_store.dart';
import 'package:home/ui/house_plan_screen.dart';

import '../support/fake_daikin.dart';
import '../support/fake_relay.dart';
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
      localized(
        HousePlanScreen(
          controller: vController,
          house: pSeed,
          link: PlanDevicesLink(infos: () => vInfos),
        ),
      ),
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
    expect(
      find.text('Pose-le dans une pièce, ou contre un mur pour une porte ou une fenêtre.'),
      findsOneWidget,
    );
  });

  testWidgets('la vue isométrique montre tous les étages et ouvre une pièce touchée', (
    pTester,
  ) async {
    await open(pTester);

    await pTester.tap(find.byKey(const Key('plan-iso-toggle')));
    await pTester.pumpAndSettle();
    expect(find.byKey(const Key('plan-iso')), findsOneWidget);
    expect(find.byKey(const Key('plan-canvas')), findsNothing);
    expect(find.text('Touche une pièce pour la régler.'), findsOneWidget);

    // Un lecteur d'écran n'a pas de pièce à toucher : chaque pièce est une action de la vue
    final vSemantics = pTester.ensureSemantics();
    final vNode = pTester.getSemantics(
      find.byWidgetPredicate(
        (pWidget) =>
            pWidget is Semantics &&
            (pWidget.properties.customSemanticsActions?.isNotEmpty ?? false),
      ),
    );
    expect(vNode.label, 'Vue isométrique');
    expect(vNode.getSemanticsData().customSemanticsActionIds, isNotEmpty);
    vSemantics.dispose();

    // Le rez-de-chaussée est le dernier étage dessiné, donc en bas de la vue
    final vBox = pTester.getRect(find.byKey(const Key('plan-iso')));
    await pTester.tapAt(Offset(vBox.center.dx, vBox.bottom - 60));
    await pTester.pumpAndSettle();
    expect(find.byKey(const Key('plan-rename')), findsOneWidget);

    Navigator.of(pTester.element(find.byKey(const Key('plan-rename')))).pop();
    await pTester.pumpAndSettle();
    await pTester.tap(find.byKey(const Key('plan-iso-toggle')));
    await pTester.pumpAndSettle();
    expect(find.byKey(const Key('plan-canvas')), findsOneWidget);
  });

  testWidgets('exporter le plan enregistre une image PNG', (pTester) async {
    pTester.view.physicalSize = const Size(800, 1800);
    pTester.view.devicePixelRatio = 1;
    addTearDown(pTester.view.reset);
    vStore = MemoryHousePlanStore();
    vController = HousePlanController(vStore);
    await vController.load(seed: vHouse);
    final vSaved = <(String, Uint8List)>[];
    await pTester.pumpWidget(
      localized(
        HousePlanScreen(
          controller: vController,
          house: vHouse,
          saveFile: (pName, pBytes) async {
            vSaved.add((pName, pBytes));

            return true;
          },
        ),
      ),
    );

    await pTester.runAsync(() async {
      await pTester.tap(find.byKey(const Key('plan-export')));
      for (var vWait = 0; vWait < 50 && vSaved.isEmpty; vWait++) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
    });

    expect(vSaved.single.$1, 'home-plan.png');
    expect(vSaved.single.$2.sublist(1, 4), [0x50, 0x4E, 0x47]);
  });

  testWidgets('sans moyen d\'enregistrer, l\'export n\'est pas proposé', (pTester) async {
    await open(pTester);

    expect(find.byKey(const Key('plan-export')), findsNothing);
  });

  testWidgets('la couleur de température affiche la température de la pièce', (pTester) async {
    await open(pTester);
    expect(find.text('Salon\n20,5 °C'), findsNothing);
    expect(find.byKey(const Key('plan-heat-legend')), findsNothing);

    await pTester.tap(find.byKey(const Key('plan-heat-toggle')));
    await pTester.pumpAndSettle();

    expect(find.text('Salon\n20,5 °C'), findsOneWidget);
    expect(find.byKey(const Key('plan-heat-legend')), findsOneWidget);
    expect(find.text('14,0 °C'), findsOneWidget);

    await pTester.tap(find.byKey(const Key('plan-iso-toggle')));
    await pTester.pumpAndSettle();
    expect(find.byKey(const Key('plan-iso')), findsOneWidget);
    expect(find.byKey(const Key('plan-heat-legend')), findsOneWidget);

    await pTester.tap(find.byKey(const Key('plan-iso-toggle')));
    await pTester.tap(find.byKey(const Key('plan-heat-toggle')));
    await pTester.pumpAndSettle();

    expect(find.text('Salon\n48 %'), findsOneWidget);
    expect(find.text('30 %'), findsOneWidget);
    expect(find.text('Salon\n20,5 °C'), findsNothing);

    await pTester.tap(find.byKey(const Key('plan-heat-toggle')));
    await pTester.pumpAndSettle();

    expect(find.byKey(const Key('plan-heat-legend')), findsNothing);
  });

  testWidgets('les appareils rangés dans la pièce se posent d\'un coup', (pTester) async {
    await open(pTester);
    await vController.removeDevice(PlanDeviceKind.sensor, 'a');
    await pTester.pumpWidget(
      localized(
        HousePlanScreen(
          controller: vController,
          house: vHouse,
          link: PlanDevicesLink(
            infos: () => const [
              PlanDeviceInfo(
                kind: PlanDeviceKind.sensor,
                ref: 'a',
                name: 'Capteur salon',
                room: 'Salon',
              ),
            ],
          ),
        ),
      ),
    );

    await pTester.tapAt(
      pTester.getTopLeft(find.byKey(const Key('plan-zone-Salon-0'))) + const Offset(8, 8),
    );
    await pTester.pumpAndSettle();
    await pTester.tap(find.byKey(const Key('plan-place-room-devices')));
    await pTester.pumpAndSettle();

    expect(
      vController.plan.roomOf(vController.plan.deviceOf(PlanDeviceKind.sensor, 'a')!)?.name,
      'Salon',
    );
    expect(find.byKey(const Key('plan-place-room-devices')), findsNothing);
  });

  group('réglages depuis le plan', () {
    late FakeDaikinLink vDaikin;
    late FakeRelayLink vRelayLink;
    late AcController vAc;
    late RelayController vRelays;

    Future<void> openWithDevices(WidgetTester pTester) async {
      pTester.view.physicalSize = const Size(800, 1800);
      pTester.view.devicePixelRatio = 1;
      addTearDown(pTester.view.reset);
      vDaikin = FakeDaikinLink()
        ..names['10.0.0.5'] = 'Clim nord'
        ..states['10.0.0.5'] = FakeDaikinLink.coolingAt22()
        ..names['10.0.0.6'] = 'Clim sud'
        ..states['10.0.0.6'] = FakeDaikinLink.coolingAt22();
      vAc = AcController(
        MemoryAcStore([
          const AcUnit(name: 'Clim nord', host: '10.0.0.5'),
          const AcUnit(name: 'Clim sud', host: '10.0.0.6'),
        ]),
        vDaikin,
      );
      await vAc.load();
      await vAc.refresh();
      vRelayLink = FakeRelayLink();
      vRelays = RelayController(
        MemoryRelayStore([
          const RelayButton(name: 'Velux salon', host: '10.0.0.9', kind: RelayKind.velux),
        ]),
        vRelayLink,
      );
      await vRelays.load();
      vStore = MemoryHousePlanStore();
      vController = HousePlanController(vStore);
      await vController.load(seed: vHouse);
      await vController.placeDevice(PlanDeviceKind.clim, '10.0.0.5', floor: 0, x: 1000, y: 1000);
      await vController.placeDevice(
        PlanDeviceKind.relay,
        'Velux salon',
        floor: 0,
        x: 3000,
        y: 3000,
      );
      await pTester.pumpWidget(
        localized(
          HousePlanScreen(
            controller: vController,
            house: vHouse,
            link: PlanDevicesLink(
              live: Listenable.merge([vAc, vRelays]),
              infos: () => planDeviceInfos(ac: vAc, relays: vRelays),
              commands: PlanCommands(ac: vAc, relays: vRelays),
            ),
          ),
        ),
      );
    }

    testWidgets('la feuille d\'une clim l\'éteint et règle sa consigne', (pTester) async {
      await openWithDevices(pTester);

      await pTester.tap(find.byKey(const Key('plan-device-clim-10.0.0.5')));
      await pTester.pumpAndSettle();
      // La température dit qu'elle vient de la sonde de la clim, lue à l'instant
      expect(
        find.textContaining('En marche · 23,5 °C (sonde de la clim · il y a'),
        findsOneWidget,
      );
      expect(find.textContaining('· consigne 22,0 °C'), findsOneWidget);
      await pTester.tap(find.byKey(const Key('plan-device-raise')));
      await pTester.pump();
      expect(find.text('consigne 22,5 °C'), findsOneWidget);
      await pTester.pump(setpointDelay);
      await pTester.pumpAndSettle();
      expect(vDaikin.written.last.$2.setpointDegrees, 22.5);

      await pTester.tap(find.byKey(const Key('plan-device-power')));
      await pTester.pumpAndSettle();
      expect(vDaikin.written.last.$2.power, isFalse);
    });

    testWidgets('un bouton Velux demande confirmation avant l\'appui', (pTester) async {
      await openWithDevices(pTester);

      await pTester.tap(find.byKey(const Key('plan-device-relay-Velux salon')));
      await pTester.pumpAndSettle();
      await pTester.tap(find.byKey(const Key('plan-device-press')));
      await pTester.pumpAndSettle();
      expect(vRelayLink.pulses, isEmpty);

      await pTester.tap(find.byKey(const Key('plan-confirm')));
      await pTester.pumpAndSettle();

      expect(vRelayLink.pulses.single.name, 'Velux salon');
      expect(find.text('Appui envoyé.'), findsOneWidget);
    });

    testWidgets('un appui refusé par le boîtier le dit', (pTester) async {
      await openWithDevices(pTester);
      vRelayLink.fail = true;

      await pTester.tap(find.byKey(const Key('plan-device-relay-Velux salon')));
      await pTester.pumpAndSettle();
      await pTester.tap(find.byKey(const Key('plan-device-press')));
      await pTester.pumpAndSettle();
      await pTester.tap(find.byKey(const Key('plan-confirm')));
      await pTester.pumpAndSettle();

      expect(find.text('Le boîtier n\'a pas répondu.'), findsOneWidget);
    });

    testWidgets('la pièce s\'éteint, se rallume et prend une consigne commune', (pTester) async {
      await openWithDevices(pTester);
      await vController.placeDevice(PlanDeviceKind.clim, '10.0.0.6', floor: 0, x: 2000, y: 1000);
      await pTester.pump();

      await pTester.tapAt(
        pTester.getTopLeft(find.byKey(const Key('plan-zone-Salon-0'))) + const Offset(8, 8),
      );
      await pTester.pumpAndSettle();
      await pTester.tap(find.byKey(const Key('plan-group-off')));
      await pTester.pumpAndSettle();
      expect(vDaikin.written.map((pWrite) => (pWrite.$1, pWrite.$2.power)).toSet(), {
        ('10.0.0.5', false),
        ('10.0.0.6', false),
      });

      vDaikin.written.clear();
      await pTester.tap(find.byKey(const Key('plan-group-on')));
      await pTester.pumpAndSettle();
      expect(vDaikin.written.every((pWrite) => pWrite.$2.power), isTrue);
      expect(vDaikin.written, hasLength(2));

      vDaikin.written.clear();
      await pTester.tap(find.byKey(const Key('plan-group-raise')));
      await pTester.pump(setpointDelay);
      await pTester.pumpAndSettle();
      expect(vDaikin.written.map((pWrite) => pWrite.$2.setpointDegrees).toSet(), {22.5});
      expect(vDaikin.written, hasLength(2));
    });

    testWidgets('une scène peut recevoir une heure fixe, affichée sur sa puce', (pTester) async {
      await openWithDevices(pTester);

      await pTester.tapAt(
        pTester.getTopLeft(find.byKey(const Key('plan-zone-Salon-0'))) + const Offset(8, 8),
      );
      await pTester.pumpAndSettle();
      await pTester.ensureVisible(find.byKey(const Key('plan-scene-add')));
      await pTester.tap(find.byKey(const Key('plan-scene-add')));
      await pTester.pumpAndSettle();
      expect(find.text('Aucune, à lancer à la main'), findsOneWidget);

      await pTester.enterText(find.byKey(const Key('scene-name')), 'Matin');
      await pTester.tap(find.byKey(const Key('scene-at')));
      await pTester.pumpAndSettle();
      await pTester.tap(find.text('OK'));
      await pTester.pumpAndSettle();
      expect(find.text('07:00'), findsOneWidget);
      await pTester.tap(find.byKey(const Key('scene-save')));
      await pTester.pumpAndSettle();

      expect(vController.plan.roomNamed('Salon')!.scenes.single.at, 420);
      expect(find.textContaining('07:00'), findsWidgets);
    });

    testWidgets('une scène se crée, se joue et se retire depuis la pièce', (pTester) async {
      await openWithDevices(pTester);

      await pTester.tapAt(
        pTester.getTopLeft(find.byKey(const Key('plan-zone-Salon-0'))) + const Offset(8, 8),
      );
      await pTester.pumpAndSettle();
      await pTester.ensureVisible(find.byKey(const Key('plan-scene-add')));
      await pTester.tap(find.byKey(const Key('plan-scene-add')));
      await pTester.pumpAndSettle();
      expect(pTester.widget<FilledButton>(find.byKey(const Key('scene-save'))).onPressed, isNull);

      await pTester.enterText(find.byKey(const Key('scene-name')), 'Confort');
      await pTester.tap(find.byKey(const Key('scene-raise')));
      await pTester.pump();
      await pTester.tap(find.byKey(const Key('scene-save')));
      await pTester.pumpAndSettle();

      expect(vController.plan.roomNamed('Salon')!.scenes.single.setpoint, 21.5);
      expect(find.byKey(const Key('plan-scene-Confort')), findsOneWidget);

      vDaikin.written.clear();
      await pTester.ensureVisible(find.byKey(const Key('plan-scene-Confort')));
      await pTester.tap(find.byKey(const Key('plan-scene-Confort')));
      await pTester.pumpAndSettle();
      expect(vDaikin.written.last.$2.setpointDegrees, 21.5);
      expect(vDaikin.written.last.$2.power, isTrue);

      await pTester.tap(find.byTooltip('Retirer la scène'));
      await pTester.pumpAndSettle();
      expect(vController.plan.roomNamed('Salon')!.scenes, isEmpty);
    });

    testWidgets('une zone ne commande que ses appareils', (pTester) async {
      await openWithDevices(pTester);
      await vController.addZone('Salon', zoneName: 'Coin repas', width: 2000, depth: 2000);
      final vZone = vController.plan.roomNamed('Salon')!.zones[1];
      await vController.placeDevice(
        PlanDeviceKind.clim,
        '10.0.0.6',
        floor: 0,
        x: vZone.x + 500,
        y: vZone.y + 500,
      );
      await pTester.pump();

      await pTester.tapAt(
        pTester.getTopLeft(find.byKey(const Key('plan-zone-Salon-0'))) + const Offset(8, 8),
      );
      await pTester.pumpAndSettle();
      await pTester.tap(find.byKey(const Key('plan-zone-control-1')));
      await pTester.pumpAndSettle();
      expect(find.text('Coin repas'), findsWidgets);
      // La feuille de la zone recouvre celle de la pièce, qui a le même bouton
      await pTester.tap(find.byKey(const Key('plan-group-off')).last);
      await pTester.pumpAndSettle();

      expect(vDaikin.written.map((pWrite) => pWrite.$1), ['10.0.0.6']);
    });
  });

  testWidgets('le plafond d\'une pièce se saisit plat, puis en rampant, et se retire', (
    pTester,
  ) async {
    await open(pTester);

    await pTester.tap(find.byKey(const Key('plan-zone-Salon-0')));
    await pTester.pumpAndSettle();
    expect(find.text('Hauteur pas encore saisie'), findsOneWidget);

    await pTester.tap(find.byKey(const Key('plan-ceiling')));
    await pTester.pumpAndSettle();
    await pTester.enterText(find.byKey(const Key('plan-ceiling-high')), '2,6');
    await pTester.tap(find.byKey(const Key('plan-dialog-save')));
    await pTester.pumpAndSettle();

    expect(vController.plan.roomNamed('Salon')!.ceiling!.high, 2.6);
    expect(find.text('2,6 m, plat'), findsOneWidget);

    await pTester.tap(find.byKey(const Key('plan-ceiling')));
    await pTester.pumpAndSettle();
    await pTester.tap(find.byKey(const Key('plan-ceiling-side')));
    await pTester.pumpAndSettle();
    await pTester.tap(find.text('Mur bas à gauche').last);
    await pTester.pumpAndSettle();
    // Sans hauteur basse, on ne peut pas enregistrer le rampant
    expect(
      pTester.widget<FilledButton>(find.byKey(const Key('plan-dialog-save'))).onPressed,
      isNull,
    );
    expect(find.byKey(const Key('plan-ceiling-low')), findsOneWidget);
    await pTester.enterText(find.byKey(const Key('plan-ceiling-low')), '1,2');
    await pTester.pumpAndSettle();
    expect(
      pTester.widget<FilledButton>(find.byKey(const Key('plan-dialog-save'))).onPressed,
      isNotNull,
    );
    await pTester.tap(find.byKey(const Key('plan-dialog-save')));
    await pTester.pumpAndSettle();
    expect(find.byKey(const Key('plan-dialog-save')), findsNothing);

    final vCeiling = vController.plan.roomNamed('Salon')!.ceiling!;
    expect(vCeiling.isSloped, isTrue);
    expect(vCeiling.low, 1.2);
    expect(find.text('De 1,2 à 2,6 m, en rampant'), findsOneWidget);

    await pTester.tap(find.byKey(const Key('plan-ceiling')));
    await pTester.pumpAndSettle();
    await pTester.tap(find.byKey(const Key('plan-ceiling-clear')));
    await pTester.pumpAndSettle();

    expect(vController.plan.roomNamed('Salon')!.ceiling, isNull);
  });
}
