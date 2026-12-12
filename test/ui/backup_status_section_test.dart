import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/archive_check.dart';
import 'package:home/storage/backup_files.dart';
import 'package:home/storage/background_files.dart';
import 'package:home/ui/backup_status_section.dart';
import 'package:intl/date_symbol_data_local.dart';

import '../support/localized.dart';

void main() {
  late Directory vFolder;
  late BackgroundFiles vFiles;

  setUpAll(initializeDateFormatting);
  setUp(() {
    vFolder = Directory.systemTemp.createTempSync('home_status');
    vFiles = BackgroundFiles(vFolder);
  });
  tearDown(() => vFolder.deleteSync(recursive: true));

  Future<void> open(WidgetTester pTester) async {
    await pTester.pumpWidget(
      localized(
        Scaffold(
          body: BackupStatusSection(files: vFiles, clock: () => DateTime(2026, 12, 12)),
        ),
      ),
    );
    for (var vTry = 0; vTry < 10; vTry++) {
      await pTester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await pTester.pump();
    }
  }

  testWidgets('sans sauvegarde ni archive voulue, seule la sauvegarde est signalée', (
    pTester,
  ) async {
    await open(pTester);

    expect(find.byKey(const Key('home-status-backup')), findsOneWidget);
    expect(find.textContaining('Aucune sauvegarde faite'), findsOneWidget);
    expect(find.byKey(const Key('home-status-archive')), findsNothing);
  });

  testWidgets('une sauvegarde récente et une archive relue sont montrées', (pTester) async {
    await pTester.runAsync(() async {
      await BackupFiles(vFolder).markBackup(DateTime(2026, 12, 10));
      await vFiles.setArchiveEnabled(pOn: true);
      await vFiles.saveArchiveReport(ArchiveReport(at: DateTime(2026, 12, 7), files: 12));
    });
    await open(pTester);

    expect(find.byKey(const Key('home-status-backup')), findsOneWidget);
    expect(find.byKey(const Key('home-status-archive')), findsOneWidget);
    expect(find.textContaining('Dernière'), findsNWidgets(2));
  });

  testWidgets('une archive mal relue le dit', (pTester) async {
    await pTester.runAsync(() async {
      await vFiles.setArchiveEnabled(pOn: true);
      await vFiles.saveArchiveReport(
        ArchiveReport(at: DateTime(2026, 12, 7), files: 9, problems: const ['pieces.json']),
      );
    });
    await open(pTester);

    expect(find.textContaining('défectueuse (pieces.json)'), findsOneWidget);
  });
}
