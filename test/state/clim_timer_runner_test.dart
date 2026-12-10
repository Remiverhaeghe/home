import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/clim_timers.dart';
import 'package:home/logic/daikin.dart';
import 'package:home/logic/onecta.dart';
import 'package:home/state/clim_timer_runner.dart';
import 'package:home/storage/clim_timer_store.dart';
import 'package:home/storage/scene_runs_store.dart';

const _timer = ClimTimer(
  host: '192.168.1.20',
  weekdays: {1, 2, 3, 4, 5, 6, 7},
  minute: 390,
  on: true,
  mode: DaikinMode.heat,
  setpoint: 21,
);

void main() {
  test('chaque mode du téléphone a son mode Onecta', () {
    expect(onectaModeFor(DaikinMode.auto), OnectaMode.auto);
    expect(onectaModeFor(DaikinMode.dry), OnectaMode.dry);
    expect(onectaModeFor(DaikinMode.cool), OnectaMode.cooling);
    expect(onectaModeFor(DaikinMode.heat), OnectaMode.heating);
    expect(onectaModeFor(DaikinMode.fan), OnectaMode.fanOnly);
  });

  test('sans contrôleur, la programmation échoue sans planter', () async {
    expect(await applyClimTimer(_timer), isFalse);
    expect(
      await applyClimTimer(const ClimTimer(host: 'onecta:x', weekdays: {1}, minute: 0, on: false)),
      isFalse,
    );
  });

  test(
    'une programmation due est jouée une fois, notée avant, et l\'échec n\'est pas rejoué',
    () async {
      final vRuns = MemorySceneRunsStore();
      var vCalls = 0;
      final vNow = DateTime(2026, 12, 7, 6, 40);

      final vFirst = await runDueClimTimers(
        pTimers: [_timer],
        pRuns: vRuns,
        pNow: vNow,
        pRun: (_) async {
          vCalls++;
          return false;
        },
      );
      final vSecond = await runDueClimTimers(
        pTimers: [_timer],
        pRuns: vRuns,
        pNow: vNow.add(const Duration(minutes: 5)),
        pRun: (_) async {
          vCalls++;
          return true;
        },
      );

      expect(vFirst, (failed: 1, played: 1));
      expect(vSecond, (failed: 0, played: 0));
      expect(vCalls, 1);
    },
  );

  test('le stockage en mémoire et en fichier garde les programmations', () async {
    final vMemory = MemoryClimTimerStore();
    await vMemory.save([_timer]);
    expect(await vMemory.load(), hasLength(1));

    final vDir = Directory.systemTemp.createTempSync('programmations');
    addTearDown(() => vDir.deleteSync(recursive: true));
    final vFile = FileClimTimerStore(File('${vDir.path}/programmations.json'));

    expect(await vFile.load(), isEmpty);
    await vFile.save([_timer]);
    expect((await vFile.load()).single.timeLabel, '06:30');
    await File('${vDir.path}/programmations.json').writeAsString('abîmé');
    expect(await vFile.load(), isEmpty);
  });
}
