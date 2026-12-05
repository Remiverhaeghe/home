import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/ac_units.dart';
import 'package:home/logic/plan.dart';
import 'package:home/state/ac_controller.dart';
import 'package:home/state/plan_controller.dart';
import 'package:home/state/sensors_controller.dart';
import 'package:home/storage/ac_store.dart';
import 'package:home/storage/goal_store.dart';
import 'package:home/storage/plan_store.dart';
import 'package:home/storage/sensor_store.dart';
import 'package:home/ui/goals_section.dart';

import '../support/fake_daikin.dart';
import '../support/localized.dart';

const _host = '192.168.1.20';

// Lundi 7 décembre 2026, midi.
final _now = DateTime(2026, 12, 7, 12);

void main() {
  late MemoryGoalStore vGoals;
  late PlanController vPlan;

  Future<void> open(WidgetTester pTester) async {
    final vAc = AcController(
      MemoryAcStore([const AcUnit(name: 'Salon', host: _host, sensorName: 'S1')]),
      FakeDaikinLink(),
    );
    await vAc.load();
    final vSensors = SensorsController(MemorySensorStore([]));
    await vSensors.load();
    vGoals = MemoryGoalStore();
    vPlan = PlanController(
      MemoryPlanStore(const PlanSettings(rooms: [Room(acHost: _host)])),
      vAc,
      vSensors,
      goalStore: vGoals,
    );
    await vPlan.load();
    pTester.view.physicalSize = const Size(1200, 3000);
    pTester.view.devicePixelRatio = 1;
    addTearDown(pTester.view.reset);
    await pTester.pumpWidget(
      localized(
        Scaffold(
          body: SingleChildScrollView(
            child: GoalsSection(plan: vPlan, rooms: const {_host: 'Salon'}, clock: () => _now),
          ),
        ),
      ),
    );
  }

  testWidgets('sans objectif, le dit et propose d\'en ajouter', (pTester) async {
    await open(pTester);

    expect(find.byKey(const Key('goal-none')), findsOneWidget);
    expect(find.byKey(const Key('goal-add')), findsOneWidget);
  });

  testWidgets('ajouter un objectif avec le raccourci du matin, puis le retirer', (pTester) async {
    await open(pTester);

    await pTester.tap(find.byKey(const Key('goal-add')));
    await pTester.pumpAndSettle();
    await pTester.tap(find.byKey(const Key('goal-preset-0')));
    await pTester.pump();
    await pTester.tap(find.byKey(const Key('goal-save')));
    await pTester.pumpAndSettle();

    expect(vGoals.saved, hasLength(1));
    expect(vGoals.saved.first.minute, 7 * 60);
    expect(vGoals.saved.first.temp, 21);
    expect(vGoals.saved.first.weekdays, {1, 2, 3, 4, 5});
    expect(find.textContaining('Salon : 21'), findsOneWidget);
    expect(find.textContaining('07:00'), findsWidgets);

    await pTester.tap(find.byKey(Key('goal-remove-${vGoals.saved.first.id}')));
    await pTester.pumpAndSettle();

    expect(vGoals.saved, isEmpty);
    expect(find.byKey(const Key('goal-none')), findsOneWidget);
  });

  testWidgets('« Une fois » garde le jour de la prochaine occurrence', (pTester) async {
    await open(pTester);

    await pTester.tap(find.byKey(const Key('goal-add')));
    await pTester.pumpAndSettle();
    await pTester.tap(find.byKey(const Key('goal-days-once')));
    await pTester.pump();
    await pTester.tap(find.byKey(const Key('goal-save')));
    await pTester.pumpAndSettle();

    // 7 h est passé à midi : c'est pour demain
    expect(vGoals.saved.first.date, '2026-12-08');
  });
}
