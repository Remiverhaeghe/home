import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/ac_units.dart';
import 'package:home/logic/plan.dart';
import 'package:home/logic/reading.dart';
import 'package:home/state/ac_controller.dart';
import 'package:home/state/plan_controller.dart';
import 'package:home/state/sensors_controller.dart';
import 'package:home/storage/ac_store.dart';
import 'package:home/storage/plan_store.dart';
import 'package:home/storage/sensor_store.dart';
import 'package:home/ui/heat_ready_card.dart';

import '../support/fake_daikin.dart';
import '../support/localized.dart';

const _host = '192.168.1.20';

// Lundi 7 décembre 2026, midi.
final _now = DateTime(2026, 12, 7, 12);

/// De 16 à 21 °C en 100 minutes, un relevé toutes les 5 minutes.
List<Reading> _climb(DateTime pAt) => [
  for (var vStep = 0; vStep <= 20; vStep++)
    Reading(
      at: pAt.add(Duration(minutes: 5 * vStep)),
      temp: 16 + 0.25 * vStep,
      humidity: 50,
    ),
];

void main() {
  late AcController vAc;
  late PlanController vPlan;
  late SensorsController vSensors;

  Future<void> open(WidgetTester pTester, List<Reading> pReadings) async {
    vAc = AcController(
      MemoryAcStore([const AcUnit(name: 'Salon', host: _host, sensorName: 'S1')]),
      FakeDaikinLink(),
    );
    await vAc.load();
    vSensors = SensorsController(MemorySensorStore([Sensor(name: 'S1', readings: pReadings)]));
    await vSensors.load();
    vPlan = PlanController(
      MemoryPlanStore(const PlanSettings(rooms: [Room(acHost: _host)])),
      vAc,
      vSensors,
    );
    await vPlan.load();
    pTester.view.physicalSize = const Size(1200, 3000);
    pTester.view.devicePixelRatio = 1;
    addTearDown(pTester.view.reset);
    await pTester.pumpWidget(
      localized(
        Scaffold(
          body: SingleChildScrollView(
            child: HeatReadyCard(ac: vAc, plan: vPlan, sensors: vSensors, now: _now),
          ),
        ),
      ),
    );
  }

  List<Reading> readings() => [
    ..._climb(DateTime(2026, 12, 5, 5)),
    ..._climb(DateTime(2026, 12, 6, 5)),
    Reading(at: DateTime(2026, 12, 7, 6), temp: 16.5, humidity: 50),
  ];

  String result(WidgetTester pTester) =>
      pTester.widget<Text>(find.byKey(const Key('heat-ready-result'))).data!;

  testWidgets('donne l\'heure de lancement pour la température de confort à 7 h', (pTester) async {
    await open(pTester, readings());

    // 4,5 °C à gagner à 3 °C/h : 90 minutes avant 7 h
    expect(result(pTester), contains('lancer à 05:30'));
    expect(result(pTester), contains('2 montées'));
  });

  testWidgets('une cible jamais atteinte ne reçoit pas d\'heure', (pTester) async {
    await open(pTester, readings());

    for (var vTap = 0; vTap < 8; vTap++) {
      await pTester.tap(find.byKey(const Key('heat-ready-more')));
      await pTester.pump();
    }

    expect(result(pTester), contains('jamais atteint'));
  });

  testWidgets('sans montée mesurée, le dit', (pTester) async {
    await open(pTester, [Reading(at: DateTime(2026, 12, 7, 6), temp: 16.5, humidity: 50)]);

    expect(result(pTester), contains('Pas assez de montées'));
  });
}
