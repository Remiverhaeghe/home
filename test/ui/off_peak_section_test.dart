import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/off_peak.dart';
import 'package:home/state/ac_controller.dart';
import 'package:home/state/plan_controller.dart';
import 'package:home/state/sensors_controller.dart';
import 'package:home/storage/ac_store.dart';
import 'package:home/storage/plan_store.dart';
import 'package:home/storage/sensor_store.dart';
import 'package:home/ui/off_peak_section.dart';

import '../support/fake_daikin.dart';
import '../support/localized.dart';

void main() {
  testWidgets('on les active, on règle le début puis la fin, on les retire', (pTester) async {
    final vPlan = PlanController(
      MemoryPlanStore(),
      AcController(MemoryAcStore(), FakeDaikinLink()),
      SensorsController(MemorySensorStore()),
    );
    var vAsked = const TimeOfDay(hour: 23, minute: 0);
    await pTester.pumpWidget(
      localized(
        ListenableBuilder(
          listenable: vPlan,
          builder: (pContext, _) =>
              OffPeakSection(plan: vPlan, pickTime: (pContext, pInitial) async => vAsked),
        ),
      ),
    );
    expect(find.byKey(const Key('off-peak-start')), findsNothing);

    await pTester.tap(find.byKey(const Key('off-peak-switch')));
    await pTester.pumpAndSettle();
    expect(vPlan.offPeak, OffPeak.common);
    expect(find.text('De 22:30'), findsOneWidget);
    expect(find.text('À 06:30'), findsOneWidget);

    await pTester.tap(find.byKey(const Key('off-peak-start')));
    await pTester.pumpAndSettle();
    expect(vPlan.offPeak?.startMinute, 23 * 60);

    vAsked = const TimeOfDay(hour: 7, minute: 0);
    await pTester.tap(find.byKey(const Key('off-peak-end')));
    await pTester.pumpAndSettle();
    expect(vPlan.offPeak?.endMinute, 7 * 60);

    // Une fin égale au début est refusée
    vAsked = const TimeOfDay(hour: 23, minute: 0);
    await pTester.tap(find.byKey(const Key('off-peak-end')));
    await pTester.pumpAndSettle();
    expect(vPlan.offPeak?.endMinute, 7 * 60);

    await pTester.tap(find.byKey(const Key('off-peak-switch')));
    await pTester.pumpAndSettle();
    expect(vPlan.offPeak, isNull);
  });
}
