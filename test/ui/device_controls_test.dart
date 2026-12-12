import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/ac_units.dart';
import 'package:home/logic/house_plan.dart';
import 'package:home/logic/plan_devices.dart';
import 'package:home/state/ac_controller.dart';
import 'package:home/state/plan_devices.dart';
import 'package:home/storage/ac_store.dart';
import 'package:home/ui/device_controls.dart';

import '../support/fake_daikin.dart';
import '../support/localized.dart';

void main() {
  testWidgets('quitter l\'écran juste après un appui envoie la consigne sans erreur', (
    pTester,
  ) async {
    final vDaikin = FakeDaikinLink()
      ..names['10.0.0.5'] = 'Clim'
      ..states['10.0.0.5'] = FakeDaikinLink.coolingAt22();
    final vAc = AcController(
      MemoryAcStore([const AcUnit(name: 'Clim', host: '10.0.0.5')]),
      vDaikin,
    );
    await vAc.load();
    await vAc.refresh();
    const vInfo = PlanDeviceInfo(
      kind: PlanDeviceKind.clim,
      ref: '10.0.0.5',
      name: 'Clim',
      on: true,
      target: 22,
    );

    await pTester.pumpWidget(
      localized(
        Scaffold(
          body: DeviceControls(
            info: vInfo,
            commands: PlanCommands(ac: vAc),
          ),
        ),
      ),
    );
    await pTester.tap(find.byKey(const Key('plan-device-raise')));
    await pTester.pump();

    await pTester.pumpWidget(localized(const SizedBox()));
    await pTester.pump();

    expect(pTester.takeException(), isNull);
    expect(vDaikin.written.last.$2.setpointDegrees, 22.5);
  });
}
