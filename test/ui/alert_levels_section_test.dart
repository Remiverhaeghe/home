import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/alerts.dart';
import 'package:home/storage/background_files.dart';
import 'package:home/ui/alert_levels_section.dart';

import '../support/localized.dart';

void main() {
  late Directory vFolder;

  setUp(() => vFolder = Directory.systemTemp.createTempSync('home_levels'));
  tearDown(() => vFolder.deleteSync(recursive: true));

  Future<void> settle(WidgetTester pTester) async {
    for (var vTry = 0; vTry < 10; vTry++) {
      await pTester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await pTester.pump();
    }
  }

  testWidgets('chaque alerte montre son niveau de départ et garde celui qu\'on choisit', (
    pTester,
  ) async {
    pTester.view.physicalSize = const Size(1200, 2400);
    pTester.view.devicePixelRatio = 1;
    addTearDown(pTester.view.reset);
    final vFiles = BackgroundFiles(vFolder);
    await pTester.pumpWidget(localized(Scaffold(body: AlertLevelsSection(files: vFiles))));
    await settle(pTester);

    final vHumidity = pTester.widget<DropdownButton<AlertLevel>>(
      find.byKey(const Key('level-humidity')),
    );
    expect(vHumidity.value, AlertLevel.important);
    expect(
      pTester.widget<DropdownButton<AlertLevel>>(find.byKey(const Key('level-frost'))).value,
      AlertLevel.critical,
    );

    await pTester.runAsync(() async => vHumidity.onChanged!(AlertLevel.critical));
    await settle(pTester);

    expect(await pTester.runAsync(vFiles.alertLevels), {AlertKind.humidity: AlertLevel.critical});
    expect(
      pTester.widget<DropdownButton<AlertLevel>>(find.byKey(const Key('level-humidity'))).value,
      AlertLevel.critical,
    );
  });
}
