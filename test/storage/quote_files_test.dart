import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:home/storage/quote_files.dart';

void main() {
  late Directory vTemp;

  setUp(() => vTemp = Directory.systemTemp.createTempSync('devis'));
  tearDown(() => vTemp.deleteSync(recursive: true));

  FileQuoteFiles build(
    Future<PickedQuote?> Function() pPick, {
    Future<bool> Function(String, Uint8List)? pSave,
  }) => FileQuoteFiles(
    Directory('${vTemp.path}/devis'),
    pPick,
    pSave ?? (_, _) async => true,
    clock: () => DateTime.fromMicrosecondsSinceEpoch(7),
  );

  Future<PickedQuote?> picked(String pName, [int pSize = 3]) async =>
      (name: pName, bytes: Uint8List(pSize)..fillRange(0, pSize, 5));

  test('un PDF choisi est rangé sous un nom à nous, jpeg devient jpg', () async {
    expect(await build(() => picked('Devis Dupont.PDF')).attach(), 'devis-7.pdf');
    expect(File('${vTemp.path}/devis/devis-7.pdf').readAsBytesSync(), [5, 5, 5]);
    expect(await build(() => picked('photo.jpeg')).attach(), 'devis-7.jpg');
  });

  test('renoncer, un type refusé, un fichier trop gros ou une panne ne rangent rien', () async {
    expect(await build(() async => null).attach(), isNull);
    expect(await build(() => picked('script.exe')).attach(), isNull);
    expect(await build(() => picked('sans-extension')).attach(), isNull);
    expect(await build(() => picked('gros.pdf', maxQuoteBytes + 1)).attach(), isNull);
    expect(await build(() async => throw StateError('pas de sélecteur')).attach(), isNull);
  });

  test(
    'exporter donne le contenu au sélecteur d\'enregistrement, un nom étranger est refusé',
    () async {
      String? vName;
      Uint8List? vBytes;
      final vQuotes = build(
        () => picked('d.pdf'),
        pSave: (pName, pBytes) async {
          vName = pName;
          vBytes = pBytes;

          return true;
        },
      );
      final vStored = (await vQuotes.attach())!;

      expect(await vQuotes.export(vStored), isTrue);
      expect(vName, 'devis-7.pdf');
      expect(vBytes, [5, 5, 5]);
      expect(await vQuotes.export('../x.pdf'), isFalse);
      expect(await vQuotes.export('devis-99.pdf'), isFalse);
    },
  );

  test('supprimer efface le fichier et ignore un nom hors dossier', () async {
    final vOutside = File('${vTemp.path}/dehors.pdf')..writeAsBytesSync([1]);
    final vQuotes = build(() => picked('d.pdf'));
    final vStored = (await vQuotes.attach())!;

    await vQuotes.delete('../dehors.pdf');
    await vQuotes.delete(vStored);
    await vQuotes.delete(vStored);

    expect(vOutside.existsSync(), isTrue);
    expect(File('${vTemp.path}/devis/$vStored').existsSync(), isFalse);
  });
}
