import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:home/storage/atomic_write.dart';

void main() {
  test('écrit le texte et ne laisse pas de fichier temporaire', () async {
    final vDir = await Directory.systemTemp.createTemp('atomic');
    addTearDown(() => vDir.delete(recursive: true));
    final vFile = File('${vDir.path}/a.json');
    await writeAtomically(vFile, 'un');

    expect(vFile.readAsStringSync(), 'un');
    expect(vDir.listSync().map((pFile) => pFile.path.split('/').last), ['a.json']);
  });

  test('plusieurs écritures lancées ensemble aboutissent, la dernière reste', () async {
    final vDir = await Directory.systemTemp.createTemp('atomic');
    addTearDown(() => vDir.delete(recursive: true));
    final vFile = File('${vDir.path}/a.json');
    await Future.wait([
      writeAtomically(vFile, 'a'),
      writeAtomically(vFile, 'b'),
      writeAtomically(vFile, 'c'),
    ]);

    expect(vFile.readAsStringSync(), 'c');
    expect(vDir.listSync().map((pFile) => pFile.path.split('/').last), ['a.json']);
  });

  test('une écriture qui échoue ne bloque pas la suivante', () async {
    final vDir = await Directory.systemTemp.createTemp('atomic');
    addTearDown(() => vDir.delete(recursive: true));
    final vMissing = File('${vDir.path}/absent/a.json');
    await expectLater(writeAtomically(vMissing, 'x'), throwsA(isA<FileSystemException>()));
    expect(vDir.listSync(), isEmpty);
    await Directory('${vDir.path}/absent').create();
    await writeAtomically(vMissing, 'y');

    expect(vMissing.readAsStringSync(), 'y');
  });
}
