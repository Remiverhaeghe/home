import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/house_plan.dart';
import 'package:home/logic/plan_devices.dart';
import 'package:home/ui/dashboard_running_block.dart';

import '../support/localized.dart';

void main() {
  const vClim = PlanDeviceInfo(
    kind: PlanDeviceKind.clim,
    ref: '192.168.1.20',
    name: 'Salon',
    on: true,
    temp: 19,
    target: 21,
  );
  const vOffClim = PlanDeviceInfo(
    kind: PlanDeviceKind.clim,
    ref: '192.168.1.21',
    name: 'Chambre',
    on: false,
    target: 18,
  );
  const vStove = PlanDeviceInfo(
    kind: PlanDeviceKind.stove,
    ref: 'poele',
    name: 'Poêle',
    on: true,
    target: 20,
  );
  const vSensor = PlanDeviceInfo(kind: PlanDeviceKind.sensor, ref: 'a', name: 'Salon', temp: 20);

  testWidgets('seuls les appareils allumés sont listés', (pTester) async {
    await pTester.pumpWidget(
      localized(
        const Scaffold(body: DashboardRunningBlock(infos: [vClim, vOffClim, vStove, vSensor])),
      ),
    );

    expect(find.byKey(const Key('dash-running-192.168.1.20')), findsOneWidget);
    expect(find.byKey(const Key('dash-running-poele')), findsOneWidget);
    expect(find.byKey(const Key('dash-running-192.168.1.21')), findsNothing);
    expect(find.byKey(const Key('dash-running-a')), findsNothing);
    expect(find.text('Pièce : 19,0 °C'), findsOneWidget);
    expect(find.byKey(const Key('dash-running-192.168.1.20-lower')), findsNothing);
  });

  testWidgets('rien d\'allumé : le bloc le dit', (pTester) async {
    await pTester.pumpWidget(
      localized(const Scaffold(body: DashboardRunningBlock(infos: [vOffClim]))),
    );

    expect(find.byKey(const Key('dash-running-none')), findsOneWidget);
  });

  testWidgets('« + » et « − » envoient la consigne au pas de l\'appareil', (pTester) async {
    final vSent = <(String, double)>[];
    await pTester.pumpWidget(
      localized(
        Scaffold(
          body: DashboardRunningBlock(
            infos: const [vClim],
            canAdjust: (_) => true,
            stepOf: (_) => 1,
            onSetpoint: (pInfo, pValue) async {
              vSent.add((pInfo.ref, pValue));

              return true;
            },
          ),
        ),
      ),
    );

    await pTester.tap(find.byKey(const Key('dash-running-192.168.1.20-raise')));
    await pTester.tap(find.byKey(const Key('dash-running-192.168.1.20-lower')));

    expect(vSent, [('192.168.1.20', 22.0), ('192.168.1.20', 20.0)]);
  });

  testWidgets('la consigne reste dans les bornes et un refus se signale', (pTester) async {
    const vHigh = PlanDeviceInfo(
      kind: PlanDeviceKind.clim,
      ref: 'h',
      name: 'Garage',
      on: true,
      target: 32,
    );
    final vSent = <double>[];
    await pTester.pumpWidget(
      localized(
        Scaffold(
          body: DashboardRunningBlock(
            infos: const [vHigh],
            canAdjust: (_) => true,
            onSetpoint: (pInfo, pValue) async {
              vSent.add(pValue);

              return false;
            },
          ),
        ),
      ),
    );

    await pTester.tap(find.byKey(const Key('dash-running-h-raise')));
    await pTester.pump();

    expect(vSent, [32.0]);
    expect(find.text('Garage n\'a pas pris la consigne.'), findsOneWidget);
  });
}
