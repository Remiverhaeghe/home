import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/house.dart';
import 'package:home/logic/reading.dart';
import 'package:home/state/house_controller.dart';
import 'package:home/state/sensors_controller.dart';
import 'package:home/storage/house_store.dart';
import 'package:home/storage/sensor_store.dart';
import 'package:home/ui/floor_plan_section.dart';
import 'package:home/ui/rooms_atelier_section.dart';
import 'package:home/ui/rooms_quiet_section.dart';
import 'package:home/ui/rooms_screen.dart';

import '../support/localized.dart';

void main() {
  final vNow = DateTime(2026, 11, 29, 12);

  /// Un relevé toutes les 3 h pendant six jours, presque plat.
  Sensor flat(String pName) => Sensor(
    name: pName,
    readings: [
      for (var vStep = 48; vStep > 0; vStep--)
        Reading(
          at: vNow.subtract(Duration(hours: vStep * 3)),
          temp: 17 + (vStep.isEven ? 0.3 : 0),
          humidity: 55,
        ),
    ],
  );

  const vHouse = House(
    places: {
      'a': SensorPlace(room: 'Chambre d\'amis', floor: 1, area: 14, ceiling: 2.5),
      'b': SensorPlace(room: 'Salon', floor: 0),
    },
  );

  testWidgets('le plan montre une case par pièce, étage par étage', (pTester) async {
    pTester.view.physicalSize = const Size(800, 2400);
    pTester.view.devicePixelRatio = 1;
    addTearDown(pTester.view.reset);

    await pTester.pumpWidget(
      localized(
        Scaffold(
          body: FloorPlanSection(sensors: [flat('a'), flat('b')], house: vHouse),
        ),
      ),
    );

    expect(find.text('Plan des étages'), findsOneWidget);
    expect(find.byKey(const Key('plan-Chambre d\'amis')), findsOneWidget);
    expect(find.byKey(const Key('plan-Salon')), findsOneWidget);
    expect(find.text('Premier étage'), findsOneWidget);
    expect(find.text('14 m²'), findsOneWidget);
    // Le salon n'a pas de surface : la mention le dit
    expect(find.textContaining('Surface non saisie'), findsOneWidget);
  });

  testWidgets('sans capteur rangé, le plan ne montre rien', (pTester) async {
    await pTester.pumpWidget(
      localized(
        Scaffold(
          body: FloorPlanSection(sensors: [flat('a')], house: const House()),
        ),
      ),
    );

    expect(find.text('Plan des étages'), findsNothing);
  });

  testWidgets('les pièces calmes sont nommées avec leur écart', (pTester) async {
    await pTester.pumpWidget(
      localized(
        Scaffold(
          body: RoomsQuietSection(sensors: [flat('a')], house: vHouse, now: vNow),
        ),
      ),
    );

    expect(find.text('Pièces calmes'), findsOneWidget);
    expect(find.textContaining('Chambre d\'amis : 0,3'), findsOneWidget);
  });

  testWidgets('sans pièce calme, la section disparaît', (pTester) async {
    await pTester.pumpWidget(
      localized(
        Scaffold(
          body: RoomsQuietSection(sensors: const [], house: vHouse, now: vNow),
        ),
      ),
    );

    expect(find.text('Pièces calmes'), findsNothing);
  });

  testWidgets('le fichier pour Atelier est rangé sous son nom', (pTester) async {
    String? vName;
    Uint8List? vBytes;

    await pTester.pumpWidget(
      localized(
        Scaffold(
          body: RoomsAtelierSection(
            house: vHouse,
            saveFile: (pName, pBytes) async {
              vName = pName;
              vBytes = pBytes;

              return true;
            },
          ),
        ),
      ),
    );
    await pTester.tap(find.byKey(const Key('atelier-export')));
    await pTester.pumpAndSettle();

    expect(vName, 'home-pieces.json');
    final vJson = jsonDecode(utf8.decode(vBytes!)) as Map<String, dynamic>;
    expect((vJson['pieces'] as List<dynamic>).single, {
      'nom': 'Chambre d\'amis',
      'niveau': 1,
      'surface_mm2': 14000000,
      'hauteur_mm': 2500,
    });
    expect(find.text('Fichier enregistré.'), findsOneWidget);
  });

  testWidgets('sans dimension saisie, pas de bouton d\'export', (pTester) async {
    await pTester.pumpWidget(
      localized(
        Scaffold(
          body: RoomsAtelierSection(house: const House(), saveFile: (_, _) async => true),
        ),
      ),
    );

    expect(find.byKey(const Key('atelier-export')), findsNothing);
    expect(find.textContaining('Aucune pièce n\'a de surface'), findsOneWidget);
  });

  testWidgets('toucher une pièce ouvre sa fiche', (pTester) async {
    pTester.view.physicalSize = const Size(800, 2400);
    pTester.view.devicePixelRatio = 1;
    addTearDown(pTester.view.reset);
    final vSensors = SensorsController(MemorySensorStore([flat('a')]));
    await vSensors.load();
    final vHouseController = HouseController(MemoryHouseStore(vHouse));
    await vHouseController.load();

    await pTester.pumpWidget(
      localized(RoomsScreen(sensors: vSensors, house: vHouseController, clock: () => vNow)),
    );
    await pTester.tap(find.byKey(const Key('room-Chambre d\'amis')));
    await pTester.pumpAndSettle();

    expect(find.text('Fiche : Chambre d\'amis'), findsOneWidget);
  });
}
