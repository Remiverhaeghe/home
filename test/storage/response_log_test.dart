import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/response_times.dart';
import 'package:home/storage/background_files.dart';
import 'package:home/storage/response_log.dart';

void main() {
  late Directory vFolder;

  setUp(() => vFolder = Directory.systemTemp.createTempSync('home_responses'));
  tearDown(() => vFolder.deleteSync(recursive: true));

  test('les requêtes s\'ajoutent dans l\'ordre, échecs compris', () async {
    final vLog = FileResponseLog(vFolder, pNow: () => DateTime(2026, 11, 29, 12));

    await vLog.record('192.168.x.20', 250);
    await vLog.record('192.168.x.20', null);

    final vSamples = await vLog.read();
    expect(vSamples.map((pSample) => pSample.milliseconds), [250, null]);
    expect(vSamples.first.at, DateTime(2026, 11, 29, 12));
  });

  test('sans fichier, la lecture donne une liste vide', () async {
    expect(await FileResponseLog(vFolder).read(), isEmpty);
    expect(await BackgroundFiles(vFolder).loadResponses(), isEmpty);
  });

  test('l\'appli relit ce que le service a noté', () async {
    await FileResponseLog(vFolder).record('192.168.x.30', 90);

    final vSamples = await BackgroundFiles(vFolder).loadResponses();

    expect(vSamples.single.host, '192.168.x.30');
  });

  test('plusieurs requêtes en même temps ne perdent aucune ligne', () async {
    final vLog = FileResponseLog(vFolder);

    await Future.wait([for (var vIndex = 0; vIndex < 30; vIndex++) vLog.record('a', vIndex)]);

    expect(await vLog.read(), hasLength(30));
  });

  test('un fichier trop gros est raccourci aux lignes les plus récentes', () async {
    final vFile = File('${vFolder.path}/$responseLogName');
    final vOld = [
      for (var vIndex = 0; vIndex < 3000; vIndex++)
        responseLine(DateTime(2026, 11, 1), '192.168.x.20', vIndex),
    ];
    vFile.writeAsStringSync('${vOld.join('\n')}\n');
    final vLog = FileResponseLog(vFolder, pNow: () => DateTime(2026, 11, 29));

    await vLog.record('192.168.x.20', 777);

    final vSamples = await vLog.read();
    expect(vSamples, hasLength(maxResponseLines));
    expect(vSamples.last.milliseconds, 777);
  });

  test('la mémoire sert aux tests des autres écrans', () async {
    final vLog = MemoryResponseLog(pNow: () => DateTime(2026, 11, 29));

    await vLog.record('a', 10);

    expect((await vLog.read()).single.host, 'a');
  });
}
