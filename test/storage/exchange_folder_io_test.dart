import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:home/storage/exchange_folder_io.dart';

void main() {
  late Directory vFolder;

  setUp(() => vFolder = Directory.systemTemp.createTempSync('home_exchange_io'));
  tearDown(() => vFolder.deleteSync(recursive: true));

  group('écriture', () {
    test('le fichier arrive entier, sans fichier caché qui traîne', () async {
      await writeInFolder(vFolder, 'home-releves-a1b2c3.json', '{"a":1}');

      expect(File('${vFolder.path}/home-releves-a1b2c3.json').readAsStringSync(), '{"a":1}');
      expect(
        vFolder.listSync().map((pEntity) => pEntity.uri.pathSegments.last),
        ['home-releves-a1b2c3.json'],
      );
    });

    test('un nouveau dépôt remplace l\'ancien', () async {
      await writeInFolder(vFolder, 'x.json', 'ancien');
      await writeInFolder(vFolder, 'x.json', 'nouveau');

      expect(File('${vFolder.path}/x.json').readAsStringSync(), 'nouveau');
    });

    test('un dossier absent est une erreur, pas un dossier créé', () async {
      final vMissing = Directory('${vFolder.path}/absent');

      await expectLater(
        writeInFolder(vMissing, 'x.json', 'texte'),
        throwsA(isA<FileSystemException>()),
      );
      expect(vMissing.existsSync(), isFalse);
    });
  });

  group('lecture des autres appareils', () {
    test('les fichiers des autres appareils sont lus avec leurs alertes, pas le sien', () async {
      File('${vFolder.path}/home-releves-aaaaaa.json').writeAsStringSync('mien');
      File('${vFolder.path}/home-releves-bbbbbb.json').writeAsStringSync('relais');
      File('${vFolder.path}/home-alertes-bbbbbb.jsonl').writeAsStringSync('alertes');
      File('${vFolder.path}/home-releves-cccccc.json').writeAsStringSync('sans alertes');
      File('${vFolder.path}/notes.txt').writeAsStringSync('autre');
      Directory('${vFolder.path}/home-releves-dddddd.json').createSync();

      final vExports = await readForeign(vFolder, 'aaaaaa');

      expect(vExports.map((pExport) => pExport.tag), ['bbbbbb', 'cccccc']);
      expect(vExports.first.text, 'relais');
      expect(vExports.first.alertsText, 'alertes');
      expect(vExports.last.alertsText, '');
    });

    test('un dossier vide ne donne rien', () async {
      expect(await readForeign(vFolder, 'aaaaaa'), isEmpty);
    });

    test('un dossier absent est une erreur', () async {
      await expectLater(
        readForeign(Directory('${vFolder.path}/absent'), 'aaaaaa'),
        throwsA(isA<FileSystemException>()),
      );
    });
  });
}
