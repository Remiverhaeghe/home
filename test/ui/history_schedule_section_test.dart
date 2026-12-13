import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/history_schedule.dart';
import 'package:home/storage/background_files.dart';
import 'package:home/ui/history_schedule_section.dart';

import '../support/localized.dart';

void main() {
  late Directory vFolder;

  setUp(() => vFolder = Directory.systemTemp.createTempSync('home_history_schedule'));
  tearDown(() => vFolder.deleteSync(recursive: true));

  Future<void> settle(WidgetTester pTester, bool Function() pDone) async {
    for (var vTry = 0; vTry < 40 && !pDone(); vTry++) {
      await pTester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 25)));
      await pTester.pump();
    }
  }

  testWidgets('l\'interrupteur et l\'heure écrivent les fichiers du service', (pTester) async {
    pTester.view.physicalSize = const Size(1200, 4000);
    pTester.view.devicePixelRatio = 1;
    addTearDown(pTester.view.reset);
    final vFiles = BackgroundFiles(vFolder);
    await pTester.pumpWidget(localized(Scaffold(body: HistoryScheduleSection(files: vFiles))));
    await settle(
      pTester,
      () => find.byKey(const Key('history-schedule-switch')).evaluate().isNotEmpty,
    );

    expect(find.byKey(const Key('history-schedule-hour')), findsNothing);
    await pTester.runAsync(
      () async => pTester
          .widget<SwitchListTile>(find.byKey(const Key('history-schedule-switch')))
          .onChanged!(true),
    );

    expect(await pTester.runAsync(vFiles.historyEnabled), isTrue);
    final vChoice = find.byKey(const Key('history-schedule-hour'));
    await settle(pTester, () => vChoice.evaluate().isNotEmpty);
    expect(pTester.widget<DropdownButton<int>>(vChoice).value, historyDefaultHour);

    await pTester.runAsync(() async => pTester.widget<DropdownButton<int>>(vChoice).onChanged!(21));
    expect(await pTester.runAsync(vFiles.historyStartHour), 21);
  });
}
