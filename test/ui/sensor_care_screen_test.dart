import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/climate_exchange.dart';
import 'package:home/logic/reading.dart';
import 'package:home/state/house_controller.dart';
import 'package:home/state/sensors_controller.dart';
import 'package:home/storage/house_store.dart';
import 'package:home/storage/sensor_store.dart';
import 'package:home/ui/sensor_care_screen.dart';

import '../support/localized.dart';

final _now = DateTime(2026, 11, 29, 12);

Sensor _sensor(String pName, {required DateTime pLast, double pTemp = 20, int pCount = 40}) =>
    Sensor(
      name: pName,
      readings: [
        for (var vIndex = 0; vIndex < pCount; vIndex++)
          Reading(
            at: pLast.subtract(Duration(minutes: 10 * (pCount - 1 - vIndex))),
            temp: pTemp,
            humidity: 50,
          ),
      ],
    );

void main() {
  late MemorySensorStore vStore;
  late SensorsController vController;
  late HouseController vHouse;
  late List<(String, Uint8List)> vSaved;
  var vAccept = true;

  Future<void> open(WidgetTester pTester, List<Sensor> pSensors) async {
    vStore = MemorySensorStore(pSensors);
    vController = SensorsController(vStore);
    await vController.load();
    vHouse = HouseController(MemoryHouseStore());
    vSaved = [];
    vAccept = true;
    pTester.view.physicalSize = const Size(1200, 2400);
    pTester.view.devicePixelRatio = 1;
    addTearDown(pTester.view.reset);
    await pTester.pumpWidget(
      localized(
        SensorCareScreen(
          controller: vController,
          house: vHouse,
          clock: () => _now,
          saveFile: (pName, pBytes) async {
            vSaved.add((pName, pBytes));

            return vAccept;
          },
        ),
      ),
    );
  }

  testWidgets('sans capteur muet, l\'écran le dit', (pTester) async {
    await open(pTester, [_sensor('a', pLast: _now)]);

    expect(find.byKey(const Key('care-silent-none')), findsOneWidget);
    expect(find.byKey(const Key('care-calib-need-two')), findsOneWidget);
  });

  testWidgets('un capteur muet est archivé : fichier enregistré, puis capteur retiré', (
    pTester,
  ) async {
    await open(pTester, [
      _sensor('vivant', pLast: _now),
      _sensor('muet', pLast: _now.subtract(const Duration(days: 10)), pCount: 3),
    ]);

    expect(find.textContaining('muet : aucun relevé depuis 10 jours'), findsOneWidget);
    await pTester.tap(find.byKey(const Key('care-archive-muet')));
    await pTester.pumpAndSettle();
    await pTester.tap(find.byKey(const Key('archive-confirm')));
    await pTester.pumpAndSettle();

    expect(vSaved.single.$1, 'home-archive-muet.json');
    expect(parseExchange(utf8.decode(vSaved.single.$2)).single.readings, hasLength(3));
    expect(vController.sensors.map((pSensor) => pSensor.name), ['vivant']);
    expect(find.byKey(const Key('care-silent-none')), findsOneWidget);
  });

  testWidgets('annuler la confirmation ne touche à rien', (pTester) async {
    await open(pTester, [_sensor('muet', pLast: _now.subtract(const Duration(days: 10)))]);

    await pTester.tap(find.byKey(const Key('care-archive-muet')));
    await pTester.pumpAndSettle();
    await pTester.tap(find.byKey(const Key('archive-cancel')));
    await pTester.pumpAndSettle();

    expect(vSaved, isEmpty);
    expect(vController.sensors, hasLength(1));
  });

  testWidgets('un fichier non enregistré laisse le capteur dans la liste', (pTester) async {
    await open(pTester, [_sensor('muet', pLast: _now.subtract(const Duration(days: 10)))]);
    vAccept = false;

    await pTester.tap(find.byKey(const Key('care-archive-muet')));
    await pTester.pumpAndSettle();
    await pTester.tap(find.byKey(const Key('archive-confirm')));
    await pTester.pumpAndSettle();

    expect(vController.sensors, hasLength(1));
    expect(find.textContaining('Fichier non enregistré'), findsOneWidget);
  });

  testWidgets('deux capteurs côte à côte : le décalage est conseillé puis appliqué', (
    pTester,
  ) async {
    await open(pTester, [_sensor('ref', pLast: _now), _sensor('b', pLast: _now, pTemp: 19.4)]);

    expect(find.byKey(const Key('care-calib-advice')), findsOneWidget);
    expect(find.textContaining('+0,6'), findsWidgets);

    await pTester.tap(find.byKey(const Key('care-calib-apply')));
    await pTester.pumpAndSettle();

    expect(vHouse.house.placeOf('b').offset, 0.6);
    expect(find.textContaining('Décalage de +0,6'), findsOneWidget);
  });

  testWidgets('deux capteurs qui lisent la même chose : rien à recaler', (pTester) async {
    await open(pTester, [_sensor('ref', pLast: _now), _sensor('b', pLast: _now)]);

    expect(find.byKey(const Key('care-calib-same')), findsOneWidget);
    expect(find.byKey(const Key('care-calib-apply')), findsNothing);
  });

  testWidgets('trop peu de relevés communs', (pTester) async {
    await open(pTester, [
      _sensor('ref', pLast: _now, pCount: 5),
      _sensor('b', pLast: _now, pCount: 5),
    ]);

    expect(find.byKey(const Key('care-calib-not-enough')), findsOneWidget);
  });

  testWidgets('un écart qui varie : aucun conseil', (pTester) async {
    final vUnstable = Sensor(
      name: 'b',
      readings: [
        for (var vIndex = 0; vIndex < 40; vIndex++)
          Reading(
            at: _now.subtract(Duration(minutes: 10 * (39 - vIndex))),
            temp: vIndex.isEven ? 20 : 17,
            humidity: 50,
          ),
      ],
    );
    await open(pTester, [_sensor('ref', pLast: _now), vUnstable]);

    expect(find.byKey(const Key('care-calib-unstable')), findsOneWidget);
    expect(find.byKey(const Key('care-calib-apply')), findsNothing);
  });

  testWidgets('le contrôle des relevés les compte, puis les retire sur demande', (pTester) async {
    final vBad = _sensor('a', pLast: _now, pCount: 3);
    await open(pTester, [
      Sensor(
        name: 'a',
        readings: [
          ...vBad.readings,
          Reading(at: _now.add(const Duration(days: 2)), temp: 20, humidity: 50),
          Reading(at: _now.subtract(const Duration(days: 1)), temp: 500, humidity: 50),
        ],
      ),
    ]);

    await pTester.tap(find.byKey(const Key('readings-check-run')));
    await pTester.pump();
    expect(find.byKey(const Key('readings-check-result')), findsOneWidget);
    expect(find.textContaining('2 relevés douteux'), findsOneWidget);

    await pTester.tap(find.byKey(const Key('readings-check-repair')));
    await pTester.pump();
    expect(find.byKey(const Key('readings-check-repaired')), findsOneWidget);
    expect(vController.sensors.single.readings, hasLength(3));
    expect(find.byKey(const Key('readings-check-repair')), findsNothing);
  });

  testWidgets('des relevés en ordre : le contrôle le dit, sans bouton de réparation', (
    pTester,
  ) async {
    await open(pTester, [_sensor('a', pLast: _now)]);

    await pTester.tap(find.byKey(const Key('readings-check-run')));
    await pTester.pump();

    expect(find.text('Tous les relevés sont en ordre.'), findsOneWidget);
    expect(find.byKey(const Key('readings-check-repair')), findsNothing);
  });
}
