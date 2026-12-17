import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/house.dart';
import 'package:home/logic/read_health.dart';
import 'package:home/logic/tp357.dart';
import 'package:home/storage/background_files.dart';
import 'package:home/ui/signal_section.dart';

import '../support/localized.dart';

void main() {
  final vNow = DateTime(2026, 12, 12, 23);

  test(
    'les relevés de signal et les changements de pile sont rangés dans leurs fichiers',
    () async {
      final vFolder = Directory.systemTemp.createTempSync('home_signal');
      addTearDown(() => vFolder.deleteSync(recursive: true));
      final vFiles = BackgroundFiles(vFolder);

      await vFiles.noteSignal('A', -70, vNow);
      await vFiles.noteSignal('A', -71, vNow.add(const Duration(minutes: 2)));
      await vFiles.noteBattery('A', Tp357Battery.full, vNow);
      await vFiles.noteBattery('A', Tp357Battery.medium, vNow.add(const Duration(days: 90)));

      expect((await vFiles.loadSignals())['A']!.length, 1);
      expect((await vFiles.loadBatteryHistory())['A']!.length, 2);
    },
  );

  testWidgets('la section montre le signal, la pile et l\'estimation de chaque capteur', (
    pTester,
  ) async {
    final vFolder = Directory.systemTemp.createTempSync('home_signal_ui');
    addTearDown(() => vFolder.deleteSync(recursive: true));
    final vFiles = BackgroundFiles(vFolder);
    await pTester.runAsync(() async {
      await vFiles.noteSignal('Salon', -90, vNow.subtract(const Duration(hours: 1)));
      await vFiles.noteBattery(
        'Salon',
        Tp357Battery.full,
        vNow.subtract(const Duration(days: 100)),
      );
      await vFiles.noteBattery(
        'Salon',
        Tp357Battery.medium,
        vNow.subtract(const Duration(days: 10)),
      );
    });

    await pTester.pumpWidget(
      localized(
        Scaffold(
          body: SingleChildScrollView(
            child: SignalSection(files: vFiles, clock: () => vNow),
          ),
        ),
      ),
    );
    for (var vTry = 0; vTry < 40; vTry++) {
      await pTester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await pTester.pump();
    }

    expect(find.byKey(const Key('signal-section')), findsOneWidget);
    expect(find.text('Salon'), findsOneWidget);
    expect(find.text('Signal faible'), findsOneWidget);
    expect(find.text('-90 dBm'), findsOneWidget);
    expect(find.text('moyenne'), findsOneWidget);
    expect(find.text('depuis 10 j'), findsOneWidget);
    expect(find.text('≈ 80 j'), findsOneWidget);
  });

  testWidgets('un capteur qui répond mal avec un signal faible reçoit sa cause probable', (
    pTester,
  ) async {
    final vFolder = Directory.systemTemp.createTempSync('home_signal_cause');
    addTearDown(() => vFolder.deleteSync(recursive: true));
    final vFiles = BackgroundFiles(vFolder);
    await pTester.runAsync(() async {
      await vFiles.noteSignal('Cave', -95, vNow.subtract(const Duration(hours: 2)));
      await vFiles.noteBattery('Cave', Tp357Battery.full, vNow.subtract(const Duration(days: 1)));
      await vFiles.saveHealth(
        ReadHealth({'Cave': SensorHealth(lastTry: vNow, streak: lostStreak)}),
      );
    });

    await pTester.pumpWidget(
      localized(
        Scaffold(
          body: SingleChildScrollView(
            child: SignalSection(files: vFiles, clock: () => vNow),
          ),
        ),
      ),
    );
    for (var vTry = 0; vTry < 40; vTry++) {
      await pTester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await pTester.pump();
    }

    expect(find.textContaining('Cause probable : signal faible (-95 dBm)'), findsOneWidget);
  });

  testWidgets('avec la maison, les capteurs sont réunis par pièce, la plus faible en tête', (
    pTester,
  ) async {
    final vFolder = Directory.systemTemp.createTempSync('home_signal_rooms');
    addTearDown(() => vFolder.deleteSync(recursive: true));
    final vFiles = BackgroundFiles(vFolder);
    const vHouse = House(
      places: {
        'A': SensorPlace(room: 'Salon'),
        'B': SensorPlace(room: 'Cave'),
        'C': SensorPlace(room: 'Salon'),
      },
    );
    await pTester.runAsync(() async {
      await vFiles.noteSignal('A', -60, vNow.subtract(const Duration(hours: 1)));
      await vFiles.noteSignal('B', -95, vNow.subtract(const Duration(hours: 1)));
      await vFiles.noteSignal('C', -70, vNow.subtract(const Duration(hours: 1)));
      await vFiles.noteSignal('D', -65, vNow.subtract(const Duration(hours: 1)));
    });

    await pTester.pumpWidget(
      localized(
        Scaffold(
          body: SingleChildScrollView(
            child: SignalSection(files: vFiles, house: vHouse, clock: () => vNow),
          ),
        ),
      ),
    );
    for (var vTry = 0; vTry < 40; vTry++) {
      await pTester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await pTester.pump();
    }

    double top(String pKey) => pTester.getTopLeft(find.byKey(Key(pKey))).dy;

    expect(top('signal-room-Cave'), lessThan(top('signal-room-Salon')));
    expect(top('signal-room-Salon'), lessThan(top('signal-room-')));
    expect(find.text('Sans pièce'), findsOneWidget);
  });
}
