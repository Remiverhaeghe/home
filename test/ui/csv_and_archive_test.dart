import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/reading.dart';
import 'package:home/storage/background_files.dart';
import 'package:home/logic/archive_check.dart';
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

  Future<void> showReport(WidgetTester pTester, ArchiveReport pReport) async {
    final vFolder = Directory.systemTemp.createTempSync('home_archive_report');
    addTearDown(() => vFolder.deleteSync(recursive: true));
    final vFiles = BackgroundFiles(vFolder);
    await pTester.runAsync(() => vFiles.saveArchiveReport(pReport));
    await pTester.pumpWidget(localized(Scaffold(body: AutoArchiveSection(files: vFiles))));
    for (var vTry = 0; vTry < 10; vTry++) {
      await pTester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await pTester.pump();
    }
  }

  testWidgets('une archive relue à l\'identique le dit', (pTester) async {
    await showReport(pTester, ArchiveReport(at: DateTime(2026, 12, 7), files: 12));

    expect(find.byKey(const Key('archive-report')), findsOneWidget);
    expect(find.textContaining('12 fichiers identiques à l\'original'), findsOneWidget);
  });

  testWidgets('une archive défectueuse nomme ses fichiers et déconseille de restaurer', (
    pTester,
  ) async {
    await showReport(
      pTester,
      ArchiveReport(at: DateTime(2026, 12, 7), files: 10, problems: const ['pieces.json']),
    );

    expect(find.textContaining('défectueuse (pieces.json)'), findsOneWidget);
  });

  testWidgets('sans rapport, rien n\'est affiché', (pTester) async {
    final vFolder = Directory.systemTemp.createTempSync('home_archive_none');
    addTearDown(() => vFolder.deleteSync(recursive: true));
    await pTester.pumpWidget(
      localized(Scaffold(body: AutoArchiveSection(files: BackgroundFiles(vFolder)))),
    );
    for (var vTry = 0; vTry < 5; vTry++) {
      await pTester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await pTester.pump();
    }

    expect(find.byKey(const Key('archive-report')), findsNothing);
  });

  testWidgets('la clé de récupération est montrée, et la clé publique rangée une fois notée', (
    pTester,
  ) async {
    final vFolder = Directory.systemTemp.createTempSync('home_archive_key');
    addTearDown(() => vFolder.deleteSync(recursive: true));
    final vFiles = BackgroundFiles(vFolder);
    await pTester.pumpWidget(localized(Scaffold(body: AutoArchiveSection(files: vFiles))));
    await pTester.pump();

    await pTester.runAsync(() async {
      await pTester.tap(find.byKey(const Key('archive-encryption-toggle')));
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await pTester.pump();

    expect(find.byKey(const Key('archive-key-text')), findsOneWidget);
    expect(
      pTester.widget<FilledButton>(find.byKey(const Key('archive-key-confirm'))).onPressed,
      isNull,
    );
    expect(await pTester.runAsync(vFiles.archiveKey), isNull);

    await pTester.tap(find.byKey(const Key('archive-key-noted')));
    await pTester.pump();
    await pTester.runAsync(() async {
      await pTester.tap(find.byKey(const Key('archive-key-confirm')));
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await pTester.pump();
    await pTester.pump();

    expect(await pTester.runAsync(vFiles.archiveKey), isNotNull);
    for (var vTry = 0; vTry < 10; vTry++) {
      await pTester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await pTester.pump();
    }
    expect(find.textContaining('L\'archive est chiffrée'), findsOneWidget);
  });

  testWidgets('annuler la fenêtre de la clé ne range rien', (pTester) async {
    final vFolder = Directory.systemTemp.createTempSync('home_archive_key_cancel');
    addTearDown(() => vFolder.deleteSync(recursive: true));
    final vFiles = BackgroundFiles(vFolder);
    await pTester.pumpWidget(localized(Scaffold(body: AutoArchiveSection(files: vFiles))));
    await pTester.pump();

    await pTester.runAsync(() async {
      await pTester.tap(find.byKey(const Key('archive-encryption-toggle')));
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await pTester.pump();
    await pTester.tap(find.text('Annuler'));
    for (var vTry = 0; vTry < 10; vTry++) {
      await pTester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await pTester.pump();
    }

    expect(await pTester.runAsync(vFiles.archiveKey), isNull);
    expect(find.textContaining('écrite en clair'), findsOneWidget);
  });
}
