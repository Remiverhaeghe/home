import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/archive_crypto.dart';
import 'package:home/logic/backup.dart';
import 'package:home/storage/background_files.dart';
import 'package:home/ui/archive_manage_section.dart';
import 'package:intl/date_symbol_data_local.dart';

import '../support/localized.dart';

void main() {
  late Directory vFolder;
  late BackgroundFiles vFiles;

  setUpAll(initializeDateFormatting);
  setUp(() {
    vFolder = Directory.systemTemp.createTempSync('home_archive_manage');
    vFiles = BackgroundFiles(vFolder);
    Directory('${vFolder.path}/archives').createSync();
  });
  tearDown(() => vFolder.deleteSync(recursive: true));

  Future<void> settle(WidgetTester pTester) async {
    for (var vTry = 0; vTry < 10; vTry++) {
      await pTester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await pTester.pump();
    }
  }

  Future<void> open(WidgetTester pTester, {required bool pEncrypted}) async {
    await pTester.pumpWidget(
      localized(
        Scaffold(
          body: ArchiveManageSection(
            files: vFiles,
            encrypted: pEncrypted,
            clock: () => DateTime(2026, 12, 12, 20),
          ),
        ),
      ),
    );
    await settle(pTester);
  }

  testWidgets('le poids s\'affiche et le tri garde les deux dernières', (pTester) async {
    for (final vDay in ['2026-11-01', '2026-11-08', '2026-11-15']) {
      File('${vFolder.path}/archives/home-$vDay.json').writeAsStringSync('x' * 10);
    }
    await open(pTester, pEncrypted: false);

    expect(find.textContaining('3 archives'), findsOneWidget);

    await pTester.tap(find.byKey(const Key('archive-trim')));
    await settle(pTester);

    expect(find.text('1 archive retirée'), findsOneWidget);
    expect(find.byKey(const Key('archive-trim')), findsNothing);
  });

  testWidgets('sans archive, rien n\'est affiché', (pTester) async {
    await open(pTester, pEncrypted: false);

    expect(find.byKey(const Key('archive-weight')), findsNothing);
    expect(find.byKey(const Key('archive-check-key')), findsNothing);
  });

  testWidgets('une clé jamais vérifiée le dit, puis la bonne clé est notée vérifiée', (
    pTester,
  ) async {
    final vKeys = await pTester.runAsync(newArchiveKeys);
    final vText = await pTester.runAsync(
      () => encryptArchive(
        backupJson({'maison.json': '{}'}, DateTime(2026, 12, 7)),
        vKeys!.publicKey,
      ),
    );
    File('${vFolder.path}/archives/home-2026-12-07.json').writeAsStringSync(vText!);
    await open(pTester, pEncrypted: true);

    expect(find.textContaining('jamais vérifié'), findsOneWidget);

    await pTester.tap(find.byKey(const Key('archive-check-key')));
    await settle(pTester);
    await pTester.enterText(find.byKey(const Key('archive-recovery-key')), vKeys!.recovery);
    await pTester.tap(find.byKey(const Key('archive-recovery-ok')));
    await settle(pTester);

    expect(find.textContaining('La clé ouvre l\'archive du'), findsOneWidget);
    expect(find.textContaining('Clé vérifiée le'), findsOneWidget);
    expect(await pTester.runAsync(vFiles.archiveKeyChecked), DateTime(2026, 12, 12, 20));
  });

  testWidgets('une mauvaise clé ne marque rien', (pTester) async {
    final vKeys = await pTester.runAsync(newArchiveKeys);
    final vText = await pTester.runAsync(
      () => encryptArchive(
        backupJson({'maison.json': '{}'}, DateTime(2026, 12, 7)),
        vKeys!.publicKey,
      ),
    );
    File('${vFolder.path}/archives/home-2026-12-07.json').writeAsStringSync(vText!);
    await open(pTester, pEncrypted: true);

    await pTester.tap(find.byKey(const Key('archive-check-key')));
    await settle(pTester);
    await pTester.enterText(find.byKey(const Key('archive-recovery-key')), 'AAAA');
    await pTester.tap(find.byKey(const Key('archive-recovery-ok')));
    await settle(pTester);

    expect(find.textContaining('Clé fausse'), findsOneWidget);
    expect(await pTester.runAsync(vFiles.archiveKeyChecked), isNull);
  });

  testWidgets('sans archive chiffrée, le contrôle le dit', (pTester) async {
    File('${vFolder.path}/archives/home-2026-12-07.json').writeAsStringSync('{}');
    await open(pTester, pEncrypted: true);

    await pTester.tap(find.byKey(const Key('archive-check-key')));
    await settle(pTester);

    expect(find.textContaining('Aucune archive chiffrée'), findsOneWidget);
  });
}
