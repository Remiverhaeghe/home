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
import 'package:home/ui/rooms_year_pdf.dart';

import '../support/localized.dart';

void main() {
  Future<(SensorsController, HouseController)> controllers() async {
    final vSensors = SensorsController(
      MemorySensorStore([
        Sensor(
          name: 'a',
          readings: [Reading(at: DateTime(2026, 7, 1), temp: 24, humidity: 50)],
        ),
      ]),
    );
    await vSensors.load();
    final vHouse = HouseController(
      MemoryHouseStore(const House(places: {'a': SensorPlace(room: 'Salon', floor: 0)})),
    );
    await vHouse.load();

    return (vSensors, vHouse);
  }

  Widget page(
    SensorsController pSensors,
    HouseController pHouse,
    Future<bool> Function(String, Uint8List) pSave,
  ) => localized(
    Scaffold(
      appBar: AppBar(
        actions: [
          Builder(
            builder: (pContext) => IconButton(
              key: const Key('rooms-year-pdf'),
              icon: const Icon(Icons.calendar_view_month_outlined),
              onPressed: () => exportYearPdf(
                pContext,
                pSensors: pSensors,
                pHouse: pHouse,
                pSaveFile: pSave,
                pClock: () => DateTime(2026, 12, 31, 12),
              ),
            ),
          ),
        ],
      ),
    ),
  );

  testWidgets('l\'année choisie est enregistrée en PDF', (pTester) async {
    final (vSensors, vHouse) = await controllers();
    String? vName;
    Uint8List? vBytes;

    await pTester.pumpWidget(
      page(vSensors, vHouse, (pName, pBytes) async {
        vName = pName;
        vBytes = pBytes;

        return true;
      }),
    );
    await pTester.tap(find.byKey(const Key('rooms-year-pdf')));
    await pTester.pumpAndSettle();
    await pTester.tap(find.byKey(const Key('year-choice-0')));
    await pTester.pumpAndSettle();

    expect(vName, 'home-bilan-2026.pdf');
    expect(latin1.decode(vBytes!), contains('Salon : moyenne 24,0'));
    expect(find.text('Bilan de l\'année enregistré.'), findsOneWidget);
  });

  testWidgets('une année d\'avant se choisit, fermer le choix n\'enregistre rien', (pTester) async {
    final (vSensors, vHouse) = await controllers();
    final vNames = <String>[];

    await pTester.pumpWidget(
      page(vSensors, vHouse, (pName, _) async {
        vNames.add(pName);

        return false;
      }),
    );
    await pTester.tap(find.byKey(const Key('rooms-year-pdf')));
    await pTester.pumpAndSettle();
    await pTester.tapAt(const Offset(5, 5));
    await pTester.pumpAndSettle();
    expect(vNames, isEmpty);

    await pTester.tap(find.byKey(const Key('rooms-year-pdf')));
    await pTester.pumpAndSettle();
    await pTester.tap(find.byKey(const Key('year-choice-2')));
    await pTester.pumpAndSettle();

    expect(vNames, ['home-bilan-2024.pdf']);
    expect(find.byType(SnackBar), findsNothing);
  });
}
