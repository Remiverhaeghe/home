import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:home/background/runners/history_runner.dart';
import 'package:home/logic/history_schedule.dart';
import 'package:home/logic/pending_readings.dart';
import 'package:home/logic/reading.dart';
import 'package:home/logic/tp357s.dart';
import 'package:home/storage/background_files.dart';

import '../support/fake_link.dart';

void main() {
  late Directory vFolder;
  late BackgroundFiles vFiles;
  final vNow = DateTime(2026, 12, 13, 19, 10);
  const vDevices = [
    FollowedDevice(id: 'AA:01', name: 'TP357S (0001)'),
    FollowedDevice(id: 'AA:02', name: 'TP357 (0002)'),
  ];

  setUp(() {
    vFolder = Directory.systemTemp.createTempSync('home_historique');
    vFiles = BackgroundFiles(vFolder);
  });
  tearDown(() => vFolder.deleteSync(recursive: true));

  /// Lance la récupération puis fait répondre le capteur après qu'elle écoute.
  final vNotices = <String>[];

  /// Attend que la lecture ait demandé l'historique (plus de [pBefore] demandes), pour ne faire
  /// répondre le capteur qu'une fois l'écoute en place, même sur une machine lente.
  Future<void> waitProbe(FakeTp357Link pLink, int pBefore) async {
    for (var vTry = 0; vTry < 500 && pLink.historyProbed.length <= pBefore; vTry++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }

  Future<int> run(FakeTp357Link pLink, {String? pLine, DateTime? pAt}) async {
    final vBefore = pLink.historyProbed.length;
    final vRun = fetchHistoryIfDue(
      pFiles: vFiles,
      pLink: pLink,
      pDevices: vDevices,
      pNow: pAt ?? vNow,
      pNotice: (pTitle, pBody) async => vNotices.add(pTitle),
    );
    if (pLine != null) {
      await waitProbe(pLink, vBefore);
      pLink.historyLines.add(pLine);
    }

    return vRun;
  }

  test('sans la récupération planifiée voulue, rien ne se passe', () async {
    final vLink = FakeTp357Link();

    expect(await run(vLink), 0);
    expect(vLink.historyProbed, isEmpty);
  });

  test('avant l\'heure choisie, rien ne se passe', () async {
    await vFiles.setHistoryEnabled(pOn: true);
    final vLink = FakeTp357Link();

    expect(await run(vLink, pAt: DateTime(2026, 12, 13, 18, 30)), 0);
    expect(vLink.historyProbed, isEmpty);
  });

  test('à l\'heure : seul le TP357S est relu, et le jour est marqué fait', () async {
    await vFiles.setHistoryEnabled(pOn: true);
    final vLink = FakeTp357Link();

    await run(vLink, pLine: 'relevé terminé');

    expect(vLink.historyProbed.map((pProbe) => pProbe.$1), ['AA:01']);
    expect(vLink.historyProbed.single.$2, tp357sWindows);
    expect(await vFiles.lastHistoryDone(), vNow);
    expect(await run(vLink), 0);
    expect(vLink.historyProbed, hasLength(1));
  });

  test('le lendemain, seules les 24 dernières heures sont demandées', () async {
    await vFiles.setHistoryEnabled(pOn: true);
    await vFiles.markHistoryDone(vNow.subtract(const Duration(days: 1)));
    final vLink = FakeTp357Link();

    await run(vLink, pLine: 'relevé terminé');

    expect(vLink.historyProbed.single.$2, historyDailyWindows);
  });

  test('un relevé interrompu compte un essai et ne marque pas le jour', () async {
    await vFiles.setHistoryEnabled(pOn: true);
    final vLink = FakeTp357Link();

    await run(vLink, pLine: 'relevé interrompu');

    expect(await vFiles.lastHistoryDone(), isNull);
    expect(await vFiles.historyTriesToday(vNow), 1);
  });

  test('un capteur déjà relu aujourd\'hui n\'est pas relu à l\'essai suivant', () async {
    await vFiles.setHistoryEnabled(pOn: true);
    await vFiles.noteHistorySensorDone(vNow, 'TP357S (0001)');
    final vLink = FakeTp357Link();

    expect(await run(vLink), 0);

    expect(vLink.historyProbed, isEmpty);
    expect(await vFiles.lastHistoryDone(), vNow);
  });

  test(
    'la fin se notifie : bilan si tout est rangé, avertissement au dernier essai raté',
    () async {
      await vFiles.setHistoryEnabled(pOn: true);
      final vLink = FakeTp357Link();

      await run(vLink, pLine: 'relevé interrompu');
      expect(vNotices, isEmpty);

      await vFiles.noteHistoryTry(vNow, historyMaxTries - 1);
      await run(vLink, pLine: 'relevé interrompu');
      expect(vNotices, ['Un capteur n\'a pas livré son historique']);
    },
  );

  test('l\'historique déposé est rendu une fois puis vidé', () async {
    await vFiles.appendHistory([
      pendingLine('Salon', _reading(DateTime(2026, 12, 12, 10))),
      pendingLine('Salon', _reading(DateTime(2026, 12, 12, 11))),
    ]);

    final vFirst = await vFiles.takeHistory();

    expect(vFirst.map((pItem) => pItem.sensor), ['Salon', 'Salon']);
    expect(await vFiles.takeHistory(), isEmpty);
  });

  group('rattrapage après une absence', () {
    Future<(int, List<String>, List<String>)> catchUp(
      FakeTp357Link pLink,
      Duration pOutage, {
      String? pLine,
    }) async {
      final vNotes = <String>[];
      final vLog = <String>[];
      final vBefore = pLink.historyProbed.length;
      final vRun = catchUpHistory(
        pFiles: vFiles,
        pLink: pLink,
        pDevices: vDevices,
        pNow: vNow,
        pOutage: pOutage,
        pOutageText: '10 h 20',
        pStamp: '2026-12-13 19:10',
        pNote: vNotes.add,
        pLog: (pLine) async => vLog.add(pLine),
      );
      if (pLine != null) {
        await waitProbe(pLink, vBefore);
        pLink.historyLines.add(pLine);
      }

      return (await vRun, vNotes, vLog);
    }

    test('moins d\'une heure d\'absence : rien n\'est relu ni noté', () async {
      final vLink = FakeTp357Link();
      final (vCount, vNotes, vLog) = await catchUp(vLink, const Duration(minutes: 40));

      expect(vCount, 0);
      expect(vLink.historyProbed, isEmpty);
      expect(vNotes, isEmpty);
      expect(vLog, isEmpty);
    });

    test('après dix heures, le TP357S est relu sur 24 h même sans réglage du soir', () async {
      final vLink = FakeTp357Link();
      final (_, vNotes, vLog) = await catchUp(
        vLink,
        const Duration(hours: 10, minutes: 20),
        pLine: 'relevé terminé',
      );

      expect(vLink.historyProbed.single.$1, 'AA:01');
      expect(vLink.historyProbed.single.$2, [1440, 60]);
      expect(vLog.first, contains('rattrapage après 10 h 20'));
      expect(vLog.last, contains('rattrapage fini'));
      expect(vNotes.first, contains('1 capteur(s)'));
      expect(vNotes.last, contains('complet'));
      // Le rattrapage ne compte pas comme la récupération du soir
      expect(await vFiles.lastHistoryDone(), isNull);
      expect((await vFiles.lastCatchUp())!.outage, '10 h 20');
    });

    test('un capteur qui ne livre pas son historique est nommé dans le journal', () async {
      final vLink = FakeTp357Link();
      final (_, _, vLog) = await catchUp(
        vLink,
        const Duration(hours: 2),
        pLine: 'relevé interrompu',
      );

      expect(vLog.last, contains('sans réponse : TP357S (0001)'));
    });
  });
}

Reading _reading(DateTime pAt) => Reading(at: pAt, temp: 19, humidity: 55);
