import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/round_trace.dart';
import 'package:home/storage/round_trace_log.dart';

RoundTrace _round(int pMinute) => RoundTrace(
  at: DateTime(2026, 12, 28, 10, pMinute),
  gapSeconds: 300,
  seconds: 74,
  dueMinutes: 5,
  radio: 'unknown',
  appOpen: false,
  exempt: true,
  expected: 4,
  heard: null,
  read: 4,
  events: 7,
);

void main() {
  late Directory vFolder;

  setUp(() => vFolder = Directory.systemTemp.createTempSync('home_trace'));
  tearDown(() => vFolder.deleteSync(recursive: true));

  test('les tours s\'ajoutent dans l\'ordre', () async {
    final vLog = FileRoundTraceLog(vFolder);

    await vLog.record(_round(0));
    await vLog.record(_round(5));

    expect((await vLog.read()).map((pTrace) => pTrace.at.minute), [0, 5]);
  });

  test('sans fichier, la lecture donne une liste vide', () async {
    expect(await FileRoundTraceLog(vFolder).read(), isEmpty);
  });

  test('un fichier trop gros est raccourci aux dernières lignes', () async {
    final vLog = FileRoundTraceLog(vFolder);
    final vFile = File('${vFolder.path}/$roundTraceName');
    final vLine = roundTraceLine(_round(0));
    await vFile.writeAsString('${List.filled(maxRoundTraceLines + 4000, vLine).join('\n')}\n');

    await vLog.record(_round(30));

    final vTraces = await vLog.read();
    expect(vTraces, hasLength(maxRoundTraceLines));
    expect(vTraces.last.at.minute, 30);
  });
}
