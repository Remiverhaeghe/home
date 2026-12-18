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

  /// Laisse avancer les vraies lectures de fichiers et le déchiffrement. Avec [pUntil], attend que
  /// le widget attendu paraisse, avec [pGone] qu'il disparaisse (au plus quatre secondes), au lieu
  /// d'un nombre fixe de tours : sur une machine de CI chargée, une lecture peut prendre plus que
  /// quelques tours.
  Future<void> settle(WidgetTester pTester, {Finder? pUntil, Finder? pGone}) async {
    for (var vTry = 0; vTry < 400; vTry++) {
      await pTester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
      await pTester.pump();
      final vShown = pUntil == null || pUntil.evaluate().isNotEmpty;
      final vHidden = pGone == null || pGone.evaluate().isEmpty;
      if (pUntil == null && pGone == null ? vTry >= 10 : vShown && vHidden) {
        return;
      }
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
    await settle(pTester, pUntil: find.textContaining('3 archives'));

    expect(find.textContaining('3 archives'), findsOneWidget);

    await pTester.tap(find.byKey(const Key('archive-trim')));
    await settle(
      pTester,
      pUntil: find.text('1 archive retirée'),
      pGone: find.byKey(const Key('archive-trim')),
    );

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
    await settle(pTester, pUntil: find.textContaining('jamais vérifié'));

    expect(find.textContaining('jamais vérifié'), findsOneWidget);

    await pTester.tap(find.byKey(const Key('archive-check-key')));
    await settle(pTester, pUntil: find.byKey(const Key('archive-recovery-key')));
    await pTester.enterText(find.byKey(const Key('archive-recovery-key')), vKeys!.recovery);
    await pTester.tap(find.byKey(const Key('archive-recovery-ok')));
    await settle(pTester, pUntil: find.textContaining('Clé vérifiée le'));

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
    await settle(pTester, pUntil: find.byKey(const Key('archive-recovery-key')));
    await pTester.enterText(find.byKey(const Key('archive-recovery-key')), 'AAAA');
    await pTester.tap(find.byKey(const Key('archive-recovery-ok')));
    await settle(pTester, pUntil: find.textContaining('Clé fausse'));

    expect(find.textContaining('Clé fausse'), findsOneWidget);
    expect(await pTester.runAsync(vFiles.archiveKeyChecked), isNull);
  });

  testWidgets('sans archive chiffrée, le contrôle le dit', (pTester) async {
    File('${vFolder.path}/archives/home-2026-12-07.json').writeAsStringSync('{}');
    await open(pTester, pEncrypted: true);

    await pTester.tap(find.byKey(const Key('archive-check-key')));
    await settle(pTester, pUntil: find.textContaining('Aucune archive chiffrée'));

    expect(find.textContaining('Aucune archive chiffrée'), findsOneWidget);
  });
}
