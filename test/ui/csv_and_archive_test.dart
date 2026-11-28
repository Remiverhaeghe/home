import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/reading.dart';
import 'package:home/storage/background_files.dart';
import 'package:home/ui/auto_archive_section.dart';
import 'package:home/ui/csv_export_button.dart';

import '../support/localized.dart';

void main() {
  testWidgets('le CSV est enregistré sous le nom du capteur, pour la période choisie', (
    pTester,
  ) async {
    String? vName;
    String? vText;
    final vReadings = [
      Reading(at: DateTime(2026, 11, 1, 8), temp: 18, humidity: 50),
      Reading(at: DateTime(2026, 12, 7, 10), temp: 21, humidity: 48),
    ];
    await pTester.pumpWidget(
      localized(
        Scaffold(
          body: CsvExportButton(
            name: 'TP357 (1A2B)',
            readings: vReadings,
            saveFile: (pFile, pBytes) async {
              vName = pFile;
              vText = utf8.decode(Uint8List.fromList(pBytes));

              return true;
            },
          ),
        ),
      ),
    );

    await pTester.tap(find.byKey(const Key('csv-export')));
    await pTester.pumpAndSettle();
    await pTester.tap(find.byKey(const Key('csv-7')));
    await pTester.pumpAndSettle();

    expect(vName, 'home-TP357-1A2B-.csv');
    expect(vText, contains('2026-12-07 10:00;21,0;48,0'));
    expect(vText, isNot(contains('2026-11-01')));
    expect(find.text('Fichier CSV enregistré'), findsOneWidget);
  });

  testWidgets('sans relevé, le bouton d\'export est inactif', (pTester) async {
    await pTester.pumpWidget(
      localized(
        Scaffold(
          body: CsvExportButton(name: 'x', readings: const [], saveFile: (_, _) async => true),
        ),
      ),
    );

    expect(pTester.widget<IconButton>(find.byKey(const Key('csv-export'))).onPressed, isNull);
  });

  testWidgets('l\'interrupteur d\'archive écrit le fichier lu par le service', (pTester) async {
    final vFolder = Directory.systemTemp.createTempSync('home_archive_switch');
    addTearDown(() => vFolder.deleteSync(recursive: true));
    final vFiles = BackgroundFiles(vFolder);
    await pTester.pumpWidget(localized(Scaffold(body: AutoArchiveSection(files: vFiles))));

    await pTester.runAsync(
      () async =>
          pTester.widget<SwitchListTile>(find.byKey(const Key('archive-switch'))).onChanged!(true),
    );

    expect(await pTester.runAsync(vFiles.archiveEnabled), isTrue);
  });
}
