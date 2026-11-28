import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/house.dart';
import 'package:home/logic/reading.dart';
import 'package:home/state/sensors_controller.dart';
import 'package:home/storage/background_files.dart';
import 'package:home/storage/sensor_store.dart';
import 'package:home/ui/widget_rooms_screen.dart';

import '../support/localized.dart';

void main() {
  late Directory vFolder;

  setUp(() => vFolder = Directory.systemTemp.createTempSync('home_widget_rooms'));
  tearDown(() => vFolder.deleteSync(recursive: true));

  Future<void> settle(WidgetTester pTester) async {
    for (var vTry = 0; vTry < 10; vTry++) {
      await pTester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await pTester.pump();
    }
  }

  Future<BackgroundFiles> open(WidgetTester pTester, List<String> pRooms) async {
    final vFiles = BackgroundFiles(vFolder);
    final vSensors = SensorsController(
      MemorySensorStore([
        for (final vRoom in pRooms)
          Sensor(
            name: vRoom,
            readings: [Reading(at: DateTime(2026, 12, 7), temp: 19, humidity: 50)],
          ),
      ]),
    );
    await vSensors.load();
    await pTester.pumpWidget(
      localized(
        WidgetRoomsScreen(
          files: vFiles,
          sensors: vSensors,
          house: House(
            places: {for (final vRoom in pRooms) vRoom: SensorPlace(room: vRoom, floor: 0)},
          ),
        ),
      ),
    );
    await settle(pTester);

    return vFiles;
  }

  testWidgets('sans pièce qui a un relevé, l\'écran le dit', (pTester) async {
    await open(pTester, []);

    expect(find.textContaining('Aucune pièce'), findsOneWidget);
  });

  testWidgets('cocher une pièce l\'écrit dans le fichier lu par le relevé', (pTester) async {
    final vFiles = await open(pTester, ['Salon', 'Cave']);

    await pTester.tap(find.byKey(const Key('widget-room-Cave')));
    await settle(pTester);
    expect(await pTester.runAsync(vFiles.widgetRooms), ['Cave']);

    await pTester.tap(find.byKey(const Key('widget-room-Salon')));
    await settle(pTester);
    expect(await pTester.runAsync(vFiles.widgetRooms), ['Cave', 'Salon']);

    await pTester.tap(find.byKey(const Key('widget-room-Cave')));
    await settle(pTester);
    expect(await pTester.runAsync(vFiles.widgetRooms), ['Salon']);
  });

  testWidgets('au-delà de six pièces, on ne peut plus en cocher', (pTester) async {
    pTester.view.physicalSize = const Size(900, 2400);
    pTester.view.devicePixelRatio = 1;
    addTearDown(pTester.view.reset);
    final vNames = ['A', 'B', 'C', 'D', 'E', 'F', 'G'];
    final vFiles = await open(pTester, vNames);

    for (final vName in vNames) {
      await pTester.tap(find.byKey(Key('widget-room-$vName')));
      await settle(pTester);
    }

    expect(await pTester.runAsync(vFiles.widgetRooms), ['A', 'B', 'C', 'D', 'E', 'F']);
  });
}
