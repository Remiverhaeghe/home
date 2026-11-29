import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/reading.dart';
import 'package:home/state/sensors_controller.dart';
import 'package:home/storage/sensor_store.dart';
import 'package:home/ui/moved_sensors_section.dart';
import 'package:home/ui/old_readings_section.dart';

import '../support/localized.dart';

final _now = DateTime(2026, 11, 29, 10);

Sensor _shifted() {
  final vToday = DateTime(2026, 11, 29);

  return Sensor(
    name: 'chambre',
    readings: [
      for (var vAgo = 16; vAgo >= 1; vAgo--)
        for (var vHour = 0; vHour < 24; vHour += 3)
          Reading(
            at: vToday.subtract(Duration(days: vAgo)).add(Duration(hours: vHour)),
            temp: vAgo <= 2 ? 15 : 20,
            humidity: vAgo <= 2 ? 70 : 50,
          ),
    ],
  );
}

void main() {
  group('capteurs peut-être déplacés', () {
    testWidgets('un capteur à profil changé est nommé avec ses écarts', (pTester) async {
      await pTester.pumpWidget(
        localized(
          Scaffold(
            body: MovedSensorsSection(sensors: [_shifted()], now: _now),
          ),
        ),
      );

      expect(find.byKey(const Key('moved-chambre')), findsOneWidget);
      expect(find.textContaining('20 points d\'humidité'), findsOneWidget);
      expect(find.byKey(const Key('moved-none')), findsNothing);
    });

    testWidgets('sans capteur changé, la section le dit', (pTester) async {
      await pTester.pumpWidget(
        localized(
          Scaffold(
            body: MovedSensorsSection(sensors: const [], now: _now),
          ),
        ),
      );

      expect(find.byKey(const Key('moved-none')), findsOneWidget);
    });
  });

  group('vieux relevés', () {
    final vOld = Reading(at: DateTime(2024, 5, 1), temp: 19, humidity: 55);
    final vNew = Reading(at: DateTime(2026, 11, 1), temp: 20, humidity: 50);

    Future<SensorsController> open(WidgetTester pTester, {required bool pSaves}) async {
      final vController = SensorsController(
        MemorySensorStore([
          Sensor(name: 'salon', readings: [vOld, vNew]),
        ]),
      );
      await vController.load();
      final vSaved = <(String, Uint8List)>[];
      await pTester.pumpWidget(
        localized(
          Scaffold(
            body: OldReadingsSection(
              controller: vController,
              now: _now,
              saveFile: (pName, pBytes) async {
                if (pSaves) {
                  vSaved.add((pName, pBytes));
                  final vText = utf8.decode(GZipCodec().decode(pBytes));
                  expect(vText, contains('"salon",2024-05-01'));
                  expect(vText, isNot(contains('2026-11-01')));
                }

                return pSaves;
              },
            ),
          ),
        ),
      );

      return vController;
    }

    testWidgets('le fichier est écrit, puis les vieux relevés sont retirés', (pTester) async {
      final vController = await open(pTester, pSaves: true);
      expect(find.byKey(const Key('old-hint')), findsOneWidget);

      await pTester.tap(find.byKey(const Key('old-archive')));
      await pTester.pumpAndSettle();

      expect(vController.sensors.single.readings, [vNew]);
      expect(find.byKey(const Key('old-none')), findsOneWidget);
      expect(find.textContaining('1 relevé archivé et retiré'), findsOneWidget);
    });

    testWidgets('sans fichier enregistré, rien n\'est retiré', (pTester) async {
      final vController = await open(pTester, pSaves: false);

      await pTester.tap(find.byKey(const Key('old-archive')));
      await pTester.pumpAndSettle();

      expect(vController.sensors.single.readings, hasLength(2));
      expect(find.textContaining('rien n\'a été retiré'), findsOneWidget);
    });
  });
}
