import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/pending_readings.dart';
import 'package:home/logic/reading.dart';
import 'package:home/state/sensors_controller.dart';
import 'package:home/storage/background_files.dart';
import 'package:home/storage/sensor_store.dart';
import 'package:home/ui/gap_fill_section.dart';

import '../support/fake_link.dart';
import '../support/localized.dart';

void main() {
  late Directory vFolder;
  late BackgroundFiles vFiles;
  final vNow = DateTime(2026, 12, 12, 12);

  setUp(() {
    vFolder = Directory.systemTemp.createTempSync('home_gap_fill');
    vFiles = BackgroundFiles(vFolder);
  });
  tearDown(() => vFolder.deleteSync(recursive: true));

  Reading at(int pDay, int pHour, [int pMinute = 0]) =>
      Reading(at: DateTime(2026, 12, pDay, pHour, pMinute), temp: 20, humidity: 50);

  Future<void> open(WidgetTester pTester, List<Reading> pReadings, String pName) async {
    await pTester.runAsync(
      () => vFiles.saveFollowed([FollowedDevice(id: 'x', name: pName)]),
    );
    final vSensors = SensorsController(
      MemorySensorStore([Sensor(name: pName, readings: pReadings)]),
    );
    await pTester.runAsync(vSensors.load);
    await pTester.pumpWidget(
      localized(
        Scaffold(
          body: GapFillSection(
            files: vFiles,
            link: FakeTp357Link(),
            controller: vSensors,
            clock: () => vNow,
          ),
        ),
      ),
    );
    for (var vTry = 0; vTry < 10; vTry++) {
      await pTester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await pTester.pump();
    }
  }

  testWidgets('un TP357S avec un trou récent propose de le combler', (pTester) async {
    await open(pTester, [at(10, 8), at(10, 9), at(11, 20)], 'TP357S (1234)');

    expect(find.byKey(const Key('gap-fill')), findsOneWidget);
    expect(find.byKey(const Key('history-fetch')), findsOneWidget);
  });

  testWidgets('sans trou, rien n\'est montré', (pTester) async {
    await open(pTester, [at(11, 8), at(11, 8, 20), at(11, 8, 40)], 'TP357S (1234)');

    expect(find.byKey(const Key('gap-fill')), findsNothing);
  });

  testWidgets('un capteur qui n\'est pas un TP357S n\'est pas proposé', (pTester) async {
    await open(pTester, [at(10, 8), at(11, 20)], 'TP357 (1234)');

    expect(find.byKey(const Key('gap-fill')), findsNothing);
  });
}
