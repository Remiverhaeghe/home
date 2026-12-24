import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:home/background/runners/pc_nightly_runner.dart';
import 'package:home/logic/pc_bridge.dart';
import 'package:home/storage/pc_bridge_store.dart';

import '../support/fake_pc_link.dart';

void main() {
  late Directory vFolder;
  final vNow = DateTime(2026, 12, 6, 4);

  setUp(() {
    vFolder = Directory.systemTemp.createTempSync('home_nuit');
    File('${vFolder.path}/capteurs.json').writeAsStringSync('[]');
    File('${vFolder.path}/journal-erreurs.txt').writeAsStringSync('une ligne');
  });
  tearDown(() => vFolder.deleteSync(recursive: true));

  Future<void> bridge({bool pNightly = true, String pToken = 'jeton-secret'}) => FilePcBridgeStore(
    File('${vFolder.path}/pont-pc.json'),
  ).save(PcBridge(host: '192.168.1.20', port: 8765, token: pToken, nightly: pNightly));

  test('sans envoi de nuit choisi ou sans pont valide, rien ne part', () async {
    final vLink = FakePcLink();

    expect(await sendNightlyIfDue(pFolder: vFolder, pNow: vNow, pLink: vLink), 0);
    await bridge(pNightly: false);
    expect(await sendNightlyIfDue(pFolder: vFolder, pNow: vNow, pLink: vLink), 0);
    await bridge(pToken: 'court');
    expect(await sendNightlyIfDue(pFolder: vFolder, pNow: vNow, pLink: vLink), 0);
    expect(vLink.sent, isEmpty);
  });

  test('la sauvegarde et les journaux partent une fois, sans rapport vide ni jeton', () async {
    await bridge();
    final vLink = FakePcLink();

    final vDone = await sendNightlyIfDue(pFolder: vFolder, pNow: vNow, pLink: vLink);

    final vNames = vLink.sent.map((pS) => pS.$2).toList();
    expect(vDone, vNames.length);
    expect(vNames, contains('home-sauvegarde-20261206.json'));
    expect(vNames, contains('journal-erreurs-20261206.txt'));
    expect(vNames.any((pN) => pN.startsWith('home-rapport')), isFalse);
    expect(vLink.sent.expand((pS) => pS.$3).toList().length, greaterThan(0));
    // Le jeton ne fait pas partie du dépôt
    expect(
      String.fromCharCodes(vLink.sent.expand((pS) => pS.$3).toList()),
      isNot(contains('jeton-secret')),
    );

    final vAgain = await sendNightlyIfDue(
      pFolder: vFolder,
      pNow: vNow.add(const Duration(hours: 1)),
      pLink: vLink,
    );
    expect(vAgain, 0);
  });

  test('un PC qui refuse laisse la nuit non marquée : le tour suivant réessaie', () async {
    await bridge();
    final vLink = FakePcLink()..failWith = 'injoignable';
    final vNotes = <String>[];

    expect(
      await sendNightlyIfDue(pFolder: vFolder, pNow: vNow, pLink: vLink, pNote: vNotes.add),
      0,
    );
    expect(vNotes.single, contains('injoignable'));
    expect(File('${vFolder.path}/$nightlyMarkerName').existsSync(), isFalse);

    vLink.failWith = null;

    expect(
      await sendNightlyIfDue(
        pFolder: vFolder,
        pNow: vNow.add(const Duration(minutes: 30)),
        pLink: vLink,
      ),
      greaterThan(0),
    );
  });
}
