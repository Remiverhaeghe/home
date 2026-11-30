import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:home/storage/note_photos.dart';

void main() {
  late Directory vTemp;

  setUp(() => vTemp = Directory.systemTemp.createTempSync('photos'));
  tearDown(() => vTemp.deleteSync(recursive: true));

  FileNotePhotos build(Future<String?> Function() pCapture) => FileNotePhotos(
    Directory('${vTemp.path}/photos'),
    pCapture,
    clock: () => DateTime.fromMicrosecondsSinceEpoch(42),
  );

  test('la photo prise est copiée sous un nom à nous et l\'original est retiré', () async {
    final vSource = File('${vTemp.path}/camera.jpg')..writeAsBytesSync([1, 2, 3]);
    final vPhotos = build(() async => vSource.path);

    final vName = await vPhotos.take();

    expect(vName, 'note-42.jpg');
    expect(File('${vTemp.path}/photos/note-42.jpg').readAsBytesSync(), [1, 2, 3]);
    expect(vSource.existsSync(), isFalse);
  });

  test('renoncer ou échouer ne rend aucune photo', () async {
    expect(await build(() async => null).take(), isNull);
    expect(await build(() async => throw StateError('pas de caméra')).take(), isNull);
    expect(await build(() async => '${vTemp.path}/absent.jpg').take(), isNull);
  });

  test('supprimer efface le fichier et ignore un nom hors dossier', () async {
    final vSource = File('${vTemp.path}/camera.jpg')..writeAsBytesSync([9]);
    final vOutside = File('${vTemp.path}/dehors.jpg')..writeAsBytesSync([9]);
    final vPhotos = build(() async => vSource.path);
    final vName = (await vPhotos.take())!;

    await vPhotos.delete('../dehors.jpg');
    await vPhotos.delete(vName);

    expect(vOutside.existsSync(), isTrue);
    expect(File('${vTemp.path}/photos/$vName').existsSync(), isFalse);
    await vPhotos.delete(vName);
  });
}
