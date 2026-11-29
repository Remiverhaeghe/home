import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/app.dart';
import 'package:home/logic/first_run.dart';
import 'package:home/state/sensors_controller.dart';
import 'package:home/storage/background_files.dart';
import 'package:home/storage/sensor_store.dart';

void main() {
  late Directory vFolder;

  setUp(() => vFolder = Directory.systemTemp.createTempSync('home_first_run'));
  tearDown(() => vFolder.deleteSync(recursive: true));

  testWidgets('le premier lancement range les rappels choisis puis ouvre les capteurs', (
    pTester,
  ) async {
    pTester.view.physicalSize = const Size(1200, 3000);
    pTester.view.devicePixelRatio = 1;
    addTearDown(pTester.view.reset);
    final vFiles = BackgroundFiles(vFolder);
    final vSensors = SensorsController(MemorySensorStore());
    await vSensors.load();
    await pTester.pumpWidget(
      HomeApp(startTab: 1, controller: vSensors, files: vFiles, firstRun: true),
    );
    await pTester.pumpAndSettle();

    expect(find.text('Bienvenue dans Home'), findsOneWidget);
    final vChoice = find.byKey(Key('first-run-${maintenanceSuggestions[0]}'));
    await pTester.ensureVisible(vChoice);
    await pTester.runAsync(() async => pTester.widget<DropdownButton<int>>(vChoice).onChanged!(90));
    await pTester.pump();
    final vDone = find.byKey(const Key('first-run-done'));
    await pTester.ensureVisible(vDone);
    await pTester.runAsync(() async => pTester.widget<FilledButton>(vDone).onPressed!());
    for (
      var vTry = 0;
      vTry < 40 && find.text('Bienvenue dans Home').evaluate().isNotEmpty;
      vTry++
    ) {
      await pTester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 25)));
      await pTester.pump();
    }

    expect(find.text('Bienvenue dans Home'), findsNothing);
    expect(await pTester.runAsync(vFiles.firstRunDone), isTrue);
    final vReminders = await pTester.runAsync(vFiles.loadReminders);
    expect(vReminders!.single.name, maintenanceSuggestions[0]);
    expect(vReminders.single.everyDays, 90);
  });
}
