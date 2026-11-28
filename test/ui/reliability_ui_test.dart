import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/ac_units.dart';
import 'package:home/logic/alert_history.dart';
import 'package:home/logic/alerts.dart';
import 'package:home/logic/reading.dart';
import 'package:home/state/ac_controller.dart';
import 'package:home/state/sensors_controller.dart';
import 'package:home/storage/ac_store.dart';
import 'package:home/storage/background_files.dart';
import 'package:home/storage/sensor_store.dart';
import 'package:home/ui/alert_history_screen.dart';
import 'package:home/ui/alert_levels_section.dart';
import 'package:home/ui/heating_diagnostic_screen.dart';

import '../support/fake_background.dart';
import '../support/fake_daikin.dart';
import '../support/localized.dart';

void main() {
  final vNow = DateTime(2026, 12, 7, 12);

  Future<void> settle(WidgetTester pTester) async {
    for (var vTry = 0; vTry < 10; vTry++) {
      await pTester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await pTester.pump();
    }
  }

  testWidgets('le diagnostic dit l\'état de chaque capteur et de chaque appareil', (pTester) async {
    pTester.view.physicalSize = const Size(1200, 3000);
    pTester.view.devicePixelRatio = 1;
    addTearDown(pTester.view.reset);
    final vSensors = SensorsController(
      MemorySensorStore([
        Sensor(
          name: 'Frais',
          readings: [
            Reading(at: vNow.subtract(const Duration(minutes: 4)), temp: 20, humidity: 50),
          ],
        ),
        Sensor(
          name: 'Muet',
          readings: [Reading(at: vNow.subtract(const Duration(hours: 3)), temp: 20, humidity: 50)],
        ),
        const Sensor(name: 'Neuf'),
      ]),
    );
    await vSensors.load();
    final vAc = AcController(
      MemoryAcStore(const [AcUnit(name: 'Salon', host: 'a')]),
      FakeDaikinLink(),
    );
    await vAc.load();

    await pTester.pumpWidget(
      localized(HeatingDiagnosticScreen(sensors: vSensors, ac: vAc, clock: () => vNow)),
    );

    expect(find.text('En ordre, dernier relevé il y a 4 min'), findsOneWidget);
    expect(find.text('Muet, dernier relevé il y a 180 min'), findsOneWidget);
    expect(find.text('Aucun relevé reçu pour l\'instant'), findsOneWidget);
    expect(find.byKey(const Key('diag-device-Salon')), findsOneWidget);
    expect(find.text('Aucune.'), findsOneWidget);
  });

  testWidgets('le résumé de la semaine et l\'export CSV de l\'historique', (pTester) async {
    final vFolder = Directory.systemTemp.createTempSync('home_hist');
    addTearDown(() => vFolder.deleteSync(recursive: true));
    final vFiles = BackgroundFiles(vFolder);
    await pTester.runAsync(
      () => vFiles.saveAlertHistory([
        AlertEntry(
          at: vNow.subtract(const Duration(days: 1)),
          sensorName: 'Cave',
          kind: AlertKind.frost,
        ),
      ]),
    );
    String? vName;
    String? vText;

    await pTester.pumpWidget(
      localized(
        AlertHistoryScreen(
          files: vFiles,
          clock: () => vNow,
          saveFile: (pFile, pBytes) async {
            vName = pFile;
            vText = utf8.decode(Uint8List.fromList(pBytes));

            return true;
          },
        ),
      ),
    );
    await settle(pTester);

    expect(find.byKey(const Key('alert-week-frost')), findsOneWidget);
    expect(find.text('Gel : 1'), findsOneWidget);

    await pTester.tap(find.byKey(const Key('alerts-csv')));
    await settle(pTester);

    expect(vName, 'home-alertes.csv');
    expect(vText, contains(';Cave;frost'));
  });

  testWidgets('la notification d\'essai part avec les niveaux choisis', (pTester) async {
    final vFolder = Directory.systemTemp.createTempSync('home_levels_test');
    addTearDown(() => vFolder.deleteSync(recursive: true));
    final vNotifier = FakeAlertNotifier();
    pTester.view.physicalSize = const Size(1200, 3000);
    pTester.view.devicePixelRatio = 1;
    addTearDown(pTester.view.reset);

    await pTester.pumpWidget(
      localized(
        Scaffold(
          body: SingleChildScrollView(
            child: AlertLevelsSection(files: BackgroundFiles(vFolder), notifier: vNotifier),
          ),
        ),
      ),
    );
    await settle(pTester);
    await pTester.tap(find.byKey(const Key('alert-test')));
    await pTester.pump();

    expect(vNotifier.shown, hasLength(1));
    expect(vNotifier.shown.single.single.kind, AlertKind.ventilate);
  });
}
