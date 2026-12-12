import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:home/storage/backup_files.dart';
import 'package:home/storage/background_files.dart';

void main() {
  late Directory vFolder;
  late BackupFiles vFiles;

  setUp(() {
    vFolder = Directory.systemTemp.createTempSync('home_archive_files');
    vFiles = BackupFiles(vFolder);
    Directory('${vFolder.path}/archives').createSync();
    for (final vDay in ['2026-11-01', '2026-11-08', '2026-11-15']) {
      File('${vFolder.path}/archives/home-$vDay.json').writeAsStringSync('x' * 10);
    }
    File('${vFolder.path}/archives/autre.json').writeAsStringSync('zzz');
  });
  tearDown(() => vFolder.deleteSync(recursive: true));

  test('le poids ne compte que les archives datées', () async {
    final vWeight = await vFiles.archiveWeight();

    expect((vWeight.count, vWeight.bytes), (3, 30));
  });

  test('la dernière archive porte son jour', () async {
    final vLatest = await vFiles.latestArchiveDated();

    expect(vLatest!.day, DateTime(2026, 11, 15));
    expect(vLatest.text, 'x' * 10);
  });

  test('sans archive, rien n\'est renvoyé', () async {
    final vEmpty = BackupFiles(Directory.systemTemp.createTempSync('home_archive_none'));
    addTearDown(() => vEmpty.folder.deleteSync(recursive: true));

    expect(await vEmpty.latestArchiveDated(), isNull);
    expect((await vEmpty.archiveWeight()).count, 0);
  });

  test('le tri garde les plus récentes et ne touche pas aux autres fichiers', () async {
    expect(await vFiles.trimArchives(2), 1);
    expect(await vFiles.trimArchives(2), 0);

    final vNames = vFiles.archiveFiles().map((pFile) => pFile.uri.pathSegments.last).toList();
    expect(vNames, ['home-2026-11-08.json', 'home-2026-11-15.json']);
    expect(File('${vFolder.path}/archives/autre.json').existsSync(), isTrue);
  });

  test('la date du dernier contrôle de la clé se range et se relit', () async {
    final vBackground = BackgroundFiles(vFolder);

    expect(await vBackground.archiveKeyChecked(), isNull);
    await vBackground.markArchiveKeyChecked(DateTime(2026, 12, 12, 20));
    expect(await vBackground.archiveKeyChecked(), DateTime(2026, 12, 12, 20));
  });
}
