import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/reading.dart';
import 'package:home/state/ac_controller.dart';
import 'package:home/state/sensors_controller.dart';
import 'package:home/storage/ac_store.dart';
import 'package:home/storage/sensor_store.dart';
import 'package:home/ui/wall_display.dart';
import 'package:home/ui/wall_screen.dart';

import '../support/fake_daikin.dart';
import '../support/localized.dart';

class _Display implements WallDisplay {
  @override
  Future<void> enter() async {}

  @override
  Future<void> leave() async {}
}

void main() {
  Future<void> open(WidgetTester pTester, DateTime pNow, List<(String, double)> pSensors) async {
    pTester.view.physicalSize = const Size(1600, 900);
    pTester.view.devicePixelRatio = 1;
    addTearDown(pTester.view.reset);
    final vSensors = SensorsController(
      MemorySensorStore([
        for (final (vName, vTemp) in pSensors)
          Sensor(
            name: vName,
            readings: [
              Reading(at: pNow.subtract(const Duration(minutes: 2)), temp: vTemp, humidity: 50),
            ],
          ),
      ]),
    );
    final vAc = AcController(MemoryAcStore(), FakeDaikinLink());
    await vSensors.load();
    await vAc.load();
    await pTester.pumpWidget(
      localized(WallScreen(sensors: vSensors, ac: vAc, display: _Display(), clock: () => pNow)),
    );
    await pTester.pump();
  }

  Future<void> close(WidgetTester pTester) => pTester.pumpWidget(const SizedBox());

  testWidgets('une alerte en cours s\'affiche en bandeau', (pTester) async {
    await open(pTester, DateTime(2026, 12, 1, 8, 30), [('S1', 2)]);

    expect(find.byKey(const Key('wall-alerts')), findsOneWidget);
    expect(find.textContaining('Gel'), findsOneWidget);

    await close(pTester);
  });

  testWidgets('sans alerte, pas de bandeau', (pTester) async {
    await open(pTester, DateTime(2026, 12, 1, 8, 30), [('S1', 21)]);

    expect(find.byKey(const Key('wall-alerts')), findsNothing);

    await close(pTester);
  });

  testWidgets('la nuit, le fond est noir et l\'écran assombri', (pTester) async {
    await open(pTester, DateTime(2026, 12, 1, 23), [('S1', 21)]);

    expect(pTester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor, Colors.black);
    expect(pTester.widget<Opacity>(find.byType(Opacity).first).opacity, 0.5);

    await close(pTester);
  });

  testWidgets('le jour, l\'écran garde sa pleine clarté', (pTester) async {
    await open(pTester, DateTime(2026, 12, 1, 12), [('S1', 21)]);

    expect(pTester.widget<Opacity>(find.byType(Opacity).first).opacity, 1);

    await close(pTester);
  });

  testWidgets('au-delà de six pièces, l\'écran indique la page', (pTester) async {
    await open(pTester, DateTime(2026, 12, 1, 12), [
      for (var vIndex = 1; vIndex <= 7; vIndex++) ('S$vIndex', 21),
    ]);

    expect(find.byKey(const Key('wall-page')), findsOneWidget);
    expect(find.textContaining('sur 2'), findsOneWidget);

    await close(pTester);
  });
}
