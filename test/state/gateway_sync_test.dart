import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/gateway.dart';
import 'package:home/net/gateway_link.dart';
import 'package:home/state/gateway_sync.dart';
import 'package:home/storage/background_files.dart';
import 'package:home/storage/gateway_store.dart';

class _FakeGatewayLink implements GatewayLink {
  _FakeGatewayLink(
    this.body, {
    this.fails = false,
    this.statusBody = '{"capteurs": []}',
    this.statusFails = false,
  });

  final String body;
  final bool fails;
  final String statusBody;
  final bool statusFails;
  final asked = <DateTime>[];

  @override
  Future<String> readings(Gateway pGateway, DateTime pSince) async {
    asked.add(pSince);
    if (fails) {
      throw const GatewayLinkException('pas de réponse');
    }

    return body;
  }

  @override
  Future<String> status(Gateway pGateway) async {
    if (statusFails) {
      throw const GatewayLinkException('pas de réponse');
    }

    return statusBody;
  }
}

void main() {
  late Directory vFolder;
  late BackgroundFiles vFiles;
  final vNow = DateTime(2026, 12, 18, 12);
  const vReady = Gateway(host: '192.168.1.40', token: 'abcdefgh');
  final vBody = jsonEncode({
    'readings': [
      {'sensor': 'A', 'at': '2026-12-17T10:00:00', 'temp': 19.5, 'humidity': 55},
    ],
  });

  setUp(() {
    vFolder = Directory.systemTemp.createTempSync('home_gateway_sync');
    vFiles = BackgroundFiles(vFolder);
  });
  tearDown(() => vFolder.deleteSync(recursive: true));

  test('les relevés repris rejoignent l\'historique et la date de reprise est notée', () async {
    final vStore = MemoryGatewayStore(vReady);
    final vLink = _FakeGatewayLink(vBody);

    final vCount = await syncGateway(
      pStore: vStore,
      pLink: vLink,
      pFiles: vFiles,
      pKnown: {'A'},
      pNow: vNow,
    );

    expect(vCount, 1);
    expect(vLink.asked, [DateTime(2026, 12, 11, 12)]);
    expect(vStore.saved.lastSync, vNow);
    final vTaken = await vFiles.takeHistory();
    expect(vTaken.single.sensor, 'A');
    expect(vTaken.single.reading.temp, 19.5);
  });

  test(
    'l\'état de la passerelle est noté à chaque reprise, effacé quand elle ne le redonne pas',
    () async {
      final vStore = MemoryGatewayStore(vReady);
      final vHeard = jsonEncode({
        'capteurs': [
          {'sensor': 'A', 'count': 3, 'last': '2026-12-18T11:58:00'},
          {'sensor': 'B', 'count': 3, 'last': '2026-12-17T08:00:00'},
        ],
      });

      await syncGateway(
        pStore: vStore,
        pLink: _FakeGatewayLink(vBody, statusBody: vHeard),
        pFiles: vFiles,
        pKnown: {'A'},
        pNow: vNow,
      );
      expect(vStore.saved.state!.heard, 1);
      expect(vStore.saved.state!.total, 2);
      expect(vStore.saved.isSilent, isFalse);

      await syncGateway(
        pStore: vStore,
        pLink: _FakeGatewayLink(vBody, statusFails: true),
        pFiles: vFiles,
        pKnown: {'A'},
        pNow: vNow,
      );
      expect(vStore.saved.state, isNull);
      expect(vStore.saved.lastSync, vNow);
      expect(vStore.saved.token, 'abcdefgh');

      await syncGateway(
        pStore: vStore,
        pLink: _FakeGatewayLink(vBody),
        pFiles: vFiles,
        pKnown: {'A'},
        pNow: vNow,
      );
      expect(vStore.saved.isSilent, isTrue);
    },
  );

  test('sans passerelle réglée ou sans capteur connu, rien n\'est demandé', () async {
    final vLink = _FakeGatewayLink(vBody);

    expect(
      await syncGateway(
        pStore: MemoryGatewayStore(),
        pLink: vLink,
        pFiles: vFiles,
        pKnown: {'A'},
        pNow: vNow,
      ),
      isNull,
    );
    expect(
      await syncGateway(
        pStore: MemoryGatewayStore(vReady),
        pLink: vLink,
        pFiles: vFiles,
        pKnown: const {},
        pNow: vNow,
      ),
      isNull,
    );
    expect(vLink.asked, isEmpty);
  });

  test('une passerelle muette ne change rien, la prochaine reprise repart du même point', () async {
    final vStore = MemoryGatewayStore(vReady);

    final vCount = await syncGateway(
      pStore: vStore,
      pLink: _FakeGatewayLink(vBody, fails: true),
      pFiles: vFiles,
      pKnown: {'A'},
      pNow: vNow,
    );

    expect(vCount, isNull);
    expect(vStore.saved.lastSync, isNull);
    expect(await vFiles.takeHistory(), isEmpty);
  });

  test('le réglage se garde dans son fichier', () async {
    final vStore = FileGatewayStore.inFolder(vFolder);
    expect((await vStore.load()).host, '');

    await vStore.save(vReady);

    expect((await vStore.load()).token, 'abcdefgh');
    expect(File('${vFolder.path}/$gatewayFileName').existsSync(), isTrue);
  });
}
