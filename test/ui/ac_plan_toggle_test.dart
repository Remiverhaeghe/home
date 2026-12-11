import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/ac_units.dart';
import 'package:home/state/ac_controller.dart';
import 'package:home/state/plan_controller.dart';
import 'package:home/state/sensors_controller.dart';
import 'package:home/storage/ac_store.dart';
import 'package:home/storage/plan_store.dart';
import 'package:home/storage/sensor_store.dart';
import 'package:home/ui/ac_screen.dart';

import '../support/fake_daikin.dart';
import '../support/localized.dart';

void main() {
  const vHost = '192.168.1.20';
  late AcController vAc;
  late SensorsController vSensors;
  late PlanController vPlan;

  setUp(() {
    final vLink = FakeDaikinLink()
      ..names[vHost] = 'Salon'
      ..states[vHost] = FakeDaikinLink.coolingAt22();
    final vStore = MemoryAcStore()..saved = [const AcUnit(name: 'Salon', host: vHost)];
    vAc = AcController(vStore, vLink);
    vSensors = SensorsController(MemorySensorStore());
    vPlan = PlanController(MemoryPlanStore(), vAc, vSensors);
  });

  Future<void> open(WidgetTester pTester) async {
    await vSensors.load();
    await vAc.load();
    await vPlan.load();
    await pTester.pumpWidget(localized(AcScreen(controller: vAc, sensors: vSensors, plan: vPlan)));
    await pTester.pumpAndSettle();
  }

  testWidgets('sans plan proposé, la carte n\'a pas d\'interrupteur du plan', (pTester) async {
    await vSensors.load();
    await vAc.load();
    await pTester.pumpWidget(localized(AcScreen(controller: vAc, sensors: vSensors)));
    await pTester.pumpAndSettle();

    expect(find.byKey(const Key('clim-plan-192.168.1.20')), findsNothing);
  });

  testWidgets('la clim entre dans le plan, avec le planning de départ, puis en sort', (
    pTester,
  ) async {
    await open(pTester);
    expect(find.text('Piloter par le plan'), findsOneWidget);
    expect(find.textContaining('Hors plan'), findsOneWidget);
    expect(vPlan.roomOf(vHost), isNull);

    await pTester.tap(find.byKey(const Key('clim-plan-192.168.1.20')));
    await pTester.pumpAndSettle();

    expect(vPlan.roomOf(vHost), isNotNull);
    expect(vPlan.roomOf(vHost)!.schedule, isNotEmpty);
    expect(find.textContaining('Choisis un capteur'), findsOneWidget);

    await pTester.tap(find.byKey(const Key('clim-plan-192.168.1.20')));
    await pTester.pumpAndSettle();

    expect(vPlan.roomOf(vHost), isNull);
    expect(find.textContaining('Hors plan'), findsOneWidget);
  });

  testWidgets('entrer deux fois dans le plan garde le planning réglé', (pTester) async {
    await open(pTester);
    await vPlan.setSchedule(vHost, const []);

    await vPlan.setInPlan(vHost, pInPlan: true);

    expect(vPlan.roomOf(vHost)!.schedule, isEmpty);
  });
}
