import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/backup.dart';
import 'package:home/logic/pc_pack.dart';

void main() {
  final vNow = DateTime(2026, 12, 7, 14, 5, 9);

  List<PackFile> pack({
    Map<String, String> pData = const {},
    Map<String, String> pLogs = const {},
    String pRooms = '',
  }) => buildPack(
    pNow: vNow,
    pReportName: 'home-rapport-20261207-140509.txt',
    pReport: 'rapport',
    pData: pData,
    pLogs: pLogs,
    pRooms: pRooms,
  );

  test('le rapport part toujours, même sans rien d\'autre', () {
    final vFiles = pack();

    expect(vFiles.map((pFile) => pFile.name), ['home-rapport-20261207-140509.txt']);
  });

  test('la sauvegarde est un fichier daté qui se relit, et le fichier d\'échange part à part', () {
    final vFiles = pack(pData: {'capteurs.json': '{"version":1}', 'notes.json': '{}'});
    final vBackup = vFiles.firstWhere((pFile) => pFile.name == 'home-sauvegarde-20261207.json');

    expect(
      parseBackup(vBackup.text).backup?.files.keys,
      containsAll(['capteurs.json', 'notes.json']),
    );
    expect(vFiles.map((pFile) => pFile.name), contains('home-capteurs-20261207.json'));
  });

  test('les journaux gardent leur extension, un journal vide n\'est pas envoyé', () {
    final vFiles = pack(
      pLogs: {
        'journal-erreurs.txt': 'boom',
        'historique-alertes.jsonl': '{"a":1}\n',
        'temps-reponse.txt': '',
      },
      pRooms: '{"pieces":[]}',
    );

    expect(
      vFiles.map((pFile) => pFile.name),
      containsAll([
        'journal-erreurs-20261207.txt',
        'historique-alertes-20261207.jsonl',
        'home-pieces-20261207.json',
      ]),
    );
    expect(vFiles.map((pFile) => pFile.name), isNot(contains('temps-reponse-20261207.txt')));
  });

  test('les paliers de pile et le signal des capteurs partent avec les journaux', () {
    expect(packLogNames, containsAll(['piles.json', 'piles-historique.json', 'signal.json']));
  });

  test('aucun secret : ni le fichier du cloud ni celui du pont ne sont dans les listes', () {
    expect(backupFileNames, isNot(contains('onecta.json')));
    expect(backupFileNames, isNot(contains('pont-pc.json')));
    expect(packLogNames, isNot(contains('onecta.json')));
    expect(packLogNames, isNot(contains('pont-pc.json')));
    final vFiles = pack(pData: {'onecta.json': 'secret', 'pont-pc.json': 'secret'});

    expect(
      vFiles.where((pFile) => pFile.text.contains('secret') && !pFile.name.contains('sauvegarde')),
      isEmpty,
    );
    final vBackup = vFiles.firstWhere((pFile) => pFile.name.startsWith('home-sauvegarde'));
    expect(vBackup.text, isNot(contains('secret')));
  });

  test('le fichier des trames garde un en-tête et une ligne par trame', () {
    final vText = framesDump(
      pDevice: 'TP357S',
      pPeriod: 'week',
      pFrames: [
        [0xA6, 0x0F],
        [0x01],
      ],
      pNow: vNow,
    );

    expect(vText.split('\n').take(3), ['capteur : TP357S', 'période : week', 'trames : 2']);
    expect(vText, contains('\na6 0f\n01\n'));
    expect(framesFileName('week', vNow), 'home-tp357-week-20261207-140509.txt');
  });

  test('le relevé du protocole a un en-tête et un nom de fichier daté', () {
    final vNow = DateTime(2026, 12, 12, 13, 1, 2);
    final vText = probeDump(pDevice: 'TP357S (5D8A)', pLines: ['a', 'b'], pNow: vNow);

    expect(vText, startsWith('capteur : TP357S (5D8A)\npériode : sonde\nlignes : 2\n'));
    expect(vText, endsWith('a\nb\n'));
    expect(framesFileName('sonde', vNow), 'home-tp357-sonde-20261212-130102.txt');
  });
}
