import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:home/background/runners/archive_runner.dart';
import 'package:home/logic/archive_crypto.dart';
import 'package:home/logic/backup.dart';
import 'package:home/storage/background_files.dart';

void main() {
  late Directory vFolder;

  setUp(() {
    vFolder = Directory.systemTemp.createTempSync('home_archive');
    File('${vFolder.path}/capteurs.json').writeAsStringSync('[]');
    File('${vFolder.path}/poele.json').writeAsStringSync('{"password":"secret"}');
  });
  tearDown(() => vFolder.deleteSync(recursive: true));

  List<String> names() => Directory(
    '${vFolder.path}/archives',
  ).listSync().map((pF) => pF.uri.pathSegments.last).toList()..sort();

  test('sans interrupteur, rien n\'est écrit', () async {
    expect(await archiveIfDue(pFolder: vFolder, pNow: DateTime(2026, 12, 7)), isFalse);
    expect(Directory('${vFolder.path}/archives').existsSync(), isFalse);
  });

  test(
    'l\'archive est datée, lisible comme une sauvegarde, et sans le mot de passe du poêle',
    () async {
      await BackgroundFiles(vFolder).setArchiveEnabled(pOn: true);

      expect(await archiveIfDue(pFolder: vFolder, pNow: DateTime(2026, 12, 7)), isTrue);

      expect(names(), ['home-2026-12-07.json']);
      final vText = File('${vFolder.path}/archives/home-2026-12-07.json').readAsStringSync();
      expect(parseBackup(vText).backup!.files.keys, ['capteurs.json']);
      expect(vText, isNot(contains('secret')));
      expect(jsonDecode(vText)['app'], 'home');
    },
  );

  test('une archive par semaine, les quatre dernières gardées', () async {
    await BackgroundFiles(vFolder).setArchiveEnabled(pOn: true);
    final vStart = DateTime(2026, 11, 1);

    expect(await archiveIfDue(pFolder: vFolder, pNow: vStart), isTrue);
    expect(
      await archiveIfDue(pFolder: vFolder, pNow: vStart.add(const Duration(days: 3))),
      isFalse,
    );
    for (var vWeek = 1; vWeek <= 5; vWeek++) {
      await archiveIfDue(
        pFolder: vFolder,
        pNow: vStart.add(Duration(days: 7 * vWeek)),
      );
    }

    expect(names(), [
      'home-2026-11-15.json',
      'home-2026-11-22.json',
      'home-2026-11-29.json',
      'home-2026-12-06.json',
    ]);
  });

  test('sans fichier de données, pas d\'archive vide', () async {
    File('${vFolder.path}/capteurs.json').deleteSync();
    await BackgroundFiles(vFolder).setArchiveEnabled(pOn: true);

    expect(await archiveIfDue(pFolder: vFolder, pNow: DateTime(2026, 12, 7)), isFalse);
  });

  test('l\'archive écrite est relue et le résultat noté', () async {
    await BackgroundFiles(vFolder).setArchiveEnabled(pOn: true);

    await archiveIfDue(pFolder: vFolder, pNow: DateTime(2026, 12, 7));

    final vReport = await BackgroundFiles(vFolder).archiveReport();
    expect(vReport!.ok, isTrue);
    expect(vReport.files, 1);
    expect(vReport.at, DateTime(2026, 12, 7));
  });

  test(
    'avec une clé publique, l\'archive est chiffrée et se relit avec la clé de récupération',
    () async {
      final vFiles = BackgroundFiles(vFolder);
      await vFiles.setArchiveEnabled(pOn: true);
      final vKeys = await newArchiveKeys();
      await vFiles.saveArchiveKey(vKeys.publicKey);

      expect(await archiveIfDue(pFolder: vFolder, pNow: DateTime(2026, 12, 7)), isTrue);

      expect(names(), ['home-2026-12-07.json']);
      final vText = File('${vFolder.path}/archives/home-2026-12-07.json').readAsStringSync();
      expect(isEncryptedArchive(vText), isTrue);
      expect(vText, isNot(contains('capteurs')));
      final vPlain = await decryptArchive(vText, vKeys.recovery);
      expect(parseBackup(vPlain!).backup!.files.keys, ['capteurs.json']);
      expect((await vFiles.archiveReport())!.ok, isTrue);
    },
  );

  test('la clé publique se range, se relit et se retire', () async {
    final vFiles = BackgroundFiles(vFolder);

    expect(await vFiles.archiveKey(), isNull);
    await vFiles.saveArchiveKey('abc');
    expect(await vFiles.archiveKey(), 'abc');
    await vFiles.removeArchiveKey();
    expect(await vFiles.archiveKey(), isNull);
  });
}
