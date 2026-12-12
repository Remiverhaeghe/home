import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/tp357.dart';
import 'package:home/storage/background_files.dart';
import 'package:home/ui/battery_icon.dart';

import '../support/localized.dart';

void main() {
  testWidgets('chaque palier a son icône', (pTester) async {
    for (final (vLevel, vIcon) in [
      (Tp357Battery.full, Icons.battery_full),
      (Tp357Battery.medium, Icons.battery_4_bar),
      (Tp357Battery.low, Icons.battery_alert),
    ]) {
      await pTester.pumpWidget(localized(Scaffold(body: BatteryIcon(level: vLevel))));

      expect(find.byIcon(vIcon), findsOneWidget);
    }
  });

  testWidgets('l\'icône d\'un capteur vient de piles.json, rien sans palier', (pTester) async {
    final vFolder = Directory.systemTemp.createTempSync('home_battery_icon');
    addTearDown(() => vFolder.deleteSync(recursive: true));
    final vFiles = BackgroundFiles(vFolder);
    await pTester.runAsync(
      () => vFiles.noteBattery('TP357S (D455)', Tp357Battery.full, DateTime(2026, 12, 12, 23)),
    );

    await pTester.pumpWidget(
      localized(
        Scaffold(
          body: Column(
            children: [
              SensorBatteryIcon(files: vFiles, name: 'TP357S (D455)'),
              SensorBatteryIcon(files: vFiles, name: 'TP357S (BF78)'),
            ],
          ),
        ),
      ),
    );
    for (var vTry = 0; vTry < 40; vTry++) {
      await pTester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await pTester.pump();
    }

    expect(find.byKey(const Key('battery-TP357S (D455)')), findsOneWidget);
    expect(find.byKey(const Key('battery-TP357S (BF78)')), findsNothing);
  });
}
