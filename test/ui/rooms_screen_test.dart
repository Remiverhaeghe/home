import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/house.dart';
import 'package:home/logic/house_plan.dart';
import 'package:home/logic/plan_devices.dart';
import 'package:home/logic/reading.dart';
import 'package:home/state/house_controller.dart';
import 'package:home/state/house_plan_controller.dart';
import 'package:home/state/sensors_controller.dart';
import 'package:home/storage/house_plan_store.dart';
import 'package:home/storage/house_store.dart';
import 'package:home/storage/sensor_store.dart';
import 'package:home/ui/plan_heat_map.dart';
import 'package:home/ui/rooms_screen.dart';

import '../support/localized.dart';

Sensor _sensor(String pName, double pTemp, double pHumidity) => Sensor(
  name: pName,
  readings: [Reading(at: DateTime(2026, 11, 28, 8), temp: pTemp, humidity: pHumidity)],
);

void main() {
  /// Ouvre le menu des exports PDF et touche l'entrée de clé [pKey].
  Future<void> tapExport(WidgetTester pTester, String pKey) async {
    await pTester.tap(find.byKey(const Key('rooms-exports')));
    await pTester.pumpAndSettle();
    await pTester.tap(find.byKey(Key(pKey)));
    await pTester.pumpAndSettle();
  }

  testWidgets('sans pièce nommée, l\'écran dit quoi faire', (pTester) async {
    final vSensors = SensorsController(MemorySensorStore([_sensor('a', 20, 50)]));
    await vSensors.load();
    final vHouse = HouseController(MemoryHouseStore(const House()));
    await vHouse.load();

    await pTester.pumpWidget(localized(RoomsScreen(sensors: vSensors, house: vHouse)));

    expect(find.textContaining('Range les capteurs dans des pièces'), findsOneWidget);
  });

  testWidgets('les pièces sont listées avec la plus fraîche et la plus humide', (pTester) async {
    final vSensors = SensorsController(
      MemorySensorStore([_sensor('a', 21, 45), _sensor('b', 16, 72)]),
    );
    await vSensors.load();
    final vHouse = HouseController(
      MemoryHouseStore(
        const House(
          places: {
            'a': SensorPlace(room: 'Salon', floor: 0),
            'b': SensorPlace(room: 'Chambre', floor: 1),
          },
        ),
      ),
    );
    await vHouse.load();

    pTester.view.physicalSize = const Size(800, 2400);
    pTester.view.devicePixelRatio = 1;
    addTearDown(pTester.view.reset);
    await pTester.pumpWidget(localized(RoomsScreen(sensors: vSensors, house: vHouse)));

    // Une tuile de la carte thermique, une case du plan et la ligne de la liste
    expect(find.text('Chambre'), findsNWidgets(3));
    expect(find.byKey(const Key('coldest-Chambre')), findsOneWidget);
    expect(find.byTooltip('La plus fraîche'), findsOneWidget);
    expect(find.byKey(const Key('humidest-Chambre')), findsOneWidget);
    expect(find.byTooltip('La plus humide'), findsOneWidget);
    // Humidité bonne : pas de plage affichée ; trop humide : la plage visée s'ajoute
    expect(find.textContaining('Humidité visée'), findsOneWidget);
    expect(find.text('16,0 °C · 72,0 %'), findsOneWidget);
    // Sans météo, la pièce humide n'a pas de conseil d'aération
    expect(find.text('Conseils'), findsNothing);
  });

  group('bilan en PDF', () {
    Future<(SensorsController, HouseController)> controllers() async {
      final vSensors = SensorsController(MemorySensorStore([_sensor('a', 21, 45)]));
      await vSensors.load();
      final vHouse = HouseController(
        MemoryHouseStore(const House(places: {'a': SensorPlace(room: 'Salon', floor: 0)})),
      );
      await vHouse.load();

      return (vSensors, vHouse);
    }

    testWidgets('sans moyen d\'enregistrer, il n\'y a pas de bouton', (pTester) async {
      final (vSensors, vHouse) = await controllers();

      await pTester.pumpWidget(localized(RoomsScreen(sensors: vSensors, house: vHouse)));

      expect(find.byKey(const Key('rooms-exports')), findsNothing);
    });

    testWidgets('le bouton enregistre un PDF nommé home-bilan.pdf', (pTester) async {
      final (vSensors, vHouse) = await controllers();
      String? vName;
      Uint8List? vBytes;

      await pTester.pumpWidget(
        localized(
          RoomsScreen(
            sensors: vSensors,
            house: vHouse,
            clock: () => DateTime(2026, 11, 28, 12),
            saveFile: (pName, pBytes) async {
              vName = pName;
              vBytes = pBytes;

              return true;
            },
          ),
        ),
      );
      await tapExport(pTester, 'rooms-pdf');
      await pTester.pump();

      expect(vName, 'home-bilan.pdf');
      expect(latin1.decode(vBytes!), startsWith('%PDF-1.4'));
      expect(find.text('Bilan enregistré.'), findsOneWidget);
    });

    testWidgets('le rapport du mois dernier s\'enregistre sous le nom du mois', (pTester) async {
      final (vSensors, vHouse) = await controllers();
      String? vName;
      Uint8List? vBytes;

      await pTester.pumpWidget(
        localized(
          RoomsScreen(
            sensors: vSensors,
            house: vHouse,
            clock: () => DateTime(2026, 12, 3, 12),
            saveFile: (pName, pBytes) async {
              vName = pName;
              vBytes = pBytes;

              return true;
            },
          ),
        ),
      );
      await tapExport(pTester, 'rooms-month-pdf');
      await pTester.pumpAndSettle();
      await pTester.tap(find.byKey(const Key('month-choice-1')));
      await pTester.pumpAndSettle();

      expect(vName, 'home-rapport-2026-11.pdf');
      expect(latin1.decode(vBytes!), contains('Rapport de novembre 2026'));
      expect(find.text('Rapport du mois enregistré.'), findsOneWidget);
    });

    testWidgets('le rapport de la semaine dernière s\'enregistre sous le lundi', (pTester) async {
      final (vSensors, vHouse) = await controllers();
      String? vName;

      await pTester.pumpWidget(
        localized(
          RoomsScreen(
            sensors: vSensors,
            house: vHouse,
            clock: () => DateTime(2026, 12, 3, 12),
            saveFile: (pName, _) async {
              vName = pName;

              return true;
            },
          ),
        ),
      );
      await tapExport(pTester, 'rooms-week-pdf');
      await pTester.pumpAndSettle();

      expect(vName, 'home-rapport-semaine-2026-11-23.pdf');
      expect(find.text('Rapport de la semaine enregistré.'), findsOneWidget);
    });

    testWidgets('un autre mois se choisit, et fermer le choix n\'enregistre rien', (pTester) async {
      final (vSensors, vHouse) = await controllers();
      final vNames = <String>[];

      await pTester.pumpWidget(
        localized(
          RoomsScreen(
            sensors: vSensors,
            house: vHouse,
            clock: () => DateTime(2026, 12, 3, 12),
            saveFile: (pName, _) async {
              vNames.add(pName);

              return true;
            },
          ),
        ),
      );
      await tapExport(pTester, 'rooms-month-pdf');
      await pTester.pumpAndSettle();
      await pTester.tapAt(const Offset(5, 5));
      await pTester.pumpAndSettle();
      expect(vNames, isEmpty);

      await tapExport(pTester, 'rooms-month-pdf');
      await pTester.pumpAndSettle();
      await pTester.tap(find.byKey(const Key('month-choice-3')));
      await pTester.pumpAndSettle();

      expect(vNames, ['home-rapport-2026-09.pdf']);
    });

    testWidgets('renoncer à l\'enregistrement n\'affiche rien', (pTester) async {
      final (vSensors, vHouse) = await controllers();

      await pTester.pumpWidget(
        localized(RoomsScreen(sensors: vSensors, house: vHouse, saveFile: (_, _) async => false)),
      );
      await tapExport(pTester, 'rooms-pdf');
      await pTester.pump();

      expect(find.byType(SnackBar), findsNothing);
    });

    testWidgets('les échanges avec Atelier se rangent dans un bloc replié', (pTester) async {
      final (vSensors, vHouse) = await controllers();

      await pTester.pumpWidget(
        localized(RoomsScreen(sensors: vSensors, house: vHouse, saveFile: (_, _) async => true)),
      );

      expect(find.byKey(const Key('rooms-exchange')), findsOneWidget);
      expect(find.text('Échanges avec Atelier'), findsOneWidget);
    });

    testWidgets('sans pièce rangée, l\'entrée du bilan est inactive', (pTester) async {
      final vSensors = SensorsController(MemorySensorStore([_sensor('a', 21, 45)]));
      await vSensors.load();
      final vHouse = HouseController(MemoryHouseStore(const House()));
      await vHouse.load();

      await pTester.pumpWidget(
        localized(RoomsScreen(sensors: vSensors, house: vHouse, saveFile: (_, _) async => true)),
      );

      await pTester.tap(find.byKey(const Key('rooms-exports')));
      await pTester.pumpAndSettle();

      expect(
        pTester.widget<PopupMenuItem<dynamic>>(find.byKey(const Key('rooms-pdf'))).enabled,
        isFalse,
      );
    });
  });

  testWidgets('avec un plan, le champ de chaleur ouvre l\'onglet ; sans plan, rien', (
    pTester,
  ) async {
    final vSensors = SensorsController(MemorySensorStore([_sensor('a', 21, 45)]));
    await vSensors.load();
    final vHouse = HouseController(
      MemoryHouseStore(const House(places: {'a': SensorPlace(room: 'Salon', floor: 0)})),
    );
    await vHouse.load();
    final vPlan = HousePlanController(
      MemoryHousePlanStore(
        const HousePlan(
          rooms: [
            PlanRoom(
              name: 'Salon',
              floor: 0,
              zones: [PlanZone(x: 0, y: 0, width: 4000, depth: 4000)],
            ),
          ],
        ),
      ),
    );
    await vPlan.load();
    pTester.view.physicalSize = const Size(800, 2400);
    pTester.view.devicePixelRatio = 1;
    addTearDown(pTester.view.reset);

    await pTester.pumpWidget(
      localized(
        RoomsScreen(
          sensors: vSensors,
          house: vHouse,
          plan: vPlan,
          clock: () => DateTime(2026, 11, 28, 9),
        ),
      ),
    );
    expect(find.byKey(const Key('house-heat')), findsOneWidget);

    await pTester.pumpWidget(localized(RoomsScreen(sensors: vSensors, house: vHouse)));
    expect(find.byKey(const Key('house-heat')), findsNothing);
  });

  testWidgets('la fiche ouverte depuis l\'onglet reçoit le plan et l\'état des appareils', (
    pTester,
  ) async {
    final vSensors = SensorsController(MemorySensorStore([_sensor('a', 21, 45)]));
    await vSensors.load();
    final vHouse = HouseController(
      MemoryHouseStore(const House(places: {'a': SensorPlace(room: 'Salon', floor: 0)})),
    );
    await vHouse.load();
    final vPlan = HousePlanController(
      MemoryHousePlanStore(
        const HousePlan(
          rooms: [
            PlanRoom(
              name: 'Salon',
              floor: 0,
              zones: [PlanZone(x: 0, y: 0, width: 4000, depth: 4000)],
            ),
          ],
          devices: [
            PlacedDevice(kind: PlanDeviceKind.sensor, ref: 'a', floor: 0, x: 1000, y: 1000),
            PlacedDevice(kind: PlanDeviceKind.stove, ref: 'poele', floor: 0, x: 3000, y: 3000),
          ],
        ),
      ),
    );
    await vPlan.load();
    pTester.view.physicalSize = const Size(800, 4000);
    pTester.view.devicePixelRatio = 1;
    addTearDown(pTester.view.reset);

    await pTester.pumpWidget(
      localized(
        RoomsScreen(
          sensors: vSensors,
          house: vHouse,
          plan: vPlan,
          deviceInfos: () => const [
            PlanDeviceInfo(kind: PlanDeviceKind.stove, ref: 'poele', name: 'Poêle', on: true),
          ],
          clock: () => DateTime(2026, 11, 28, 9),
        ),
      ),
    );
    await pTester.tap(find.byKey(const Key('room-Salon')));
    await pTester.pumpAndSettle();

    expect(find.byKey(const Key('room-views')), findsOneWidget);
    // La carte de dessus de la fiche a reçu le poêle allumé comme foyer.
    final vTop = find.descendant(
      of: find.byKey(const Key('room-views')),
      matching: find.byType(PlanHeatMap),
    );
    expect(pTester.widget<PlanHeatMap>(vTop).sources, hasLength(1));
  });

  testWidgets('une alerte de gel s\'affiche sur la pièce concernée seulement', (pTester) async {
    // Surface haute : les tuiles des pièces sont dans une liste paresseuse
    pTester.view.physicalSize = const Size(800, 4000);
    pTester.view.devicePixelRatio = 1;
    addTearDown(pTester.view.reset);
    final vSensors = SensorsController(
      MemorySensorStore([_sensor('a', 2, 50), _sensor('b', 21, 50)]),
    );
    await vSensors.load();
    final vHouse = HouseController(
      MemoryHouseStore(
        const House(
          places: {
            'a': SensorPlace(room: 'Cave', floor: -1),
            'b': SensorPlace(room: 'Salon', floor: 0),
          },
        ),
      ),
    );
    await vHouse.load();

    await pTester.pumpWidget(
      localized(
        RoomsScreen(sensors: vSensors, house: vHouse, clock: () => DateTime(2026, 11, 28, 9)),
      ),
    );

    expect(find.byKey(const Key('room-alert-a|frost')), findsOneWidget);
    expect(find.byKey(const Key('room-alert-b|frost')), findsNothing);
  });
}
