import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/house_plan.dart';
import 'package:home/logic/plan_devices.dart';
import 'package:home/logic/temp_origin.dart';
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

  testWidgets('chaque clim s\'allume ou s\'éteint par son interrupteur', (pTester) async {
    final vSent = <(String, bool)>[];
    await pTester.pumpWidget(
      localized(
        Scaffold(
          body: DashboardRunningBlock(
            infos: const [vClim, vOffClim, vStove],
            canPower: (_) => true,
            onPower: (pInfo, {required on}) async {
              vSent.add((pInfo.ref, on));

              return true;
            },
          ),
        ),
      ),
    );

    expect(find.text('À l\'arrêt'), findsOneWidget);
    expect(find.byKey(const Key('dash-power-poele')), findsNothing);
    await pTester.tap(find.byKey(const Key('dash-power-192.168.1.21')));
    await pTester.tap(find.byKey(const Key('dash-power-192.168.1.20')));

    expect(vSent, [('192.168.1.21', true), ('192.168.1.20', false)]);
  });

  testWidgets('sans commande, ni interrupteur ni appareil éteint', (pTester) async {
    await pTester.pumpWidget(
      localized(const Scaffold(body: DashboardRunningBlock(infos: [vClim, vOffClim]))),
    );

    expect(find.byKey(const Key('dash-stopped-192.168.1.21')), findsNothing);
    expect(find.byType(Switch), findsNothing);
  });

  testWidgets('un allumage ou un arrêt refusé se signale', (pTester) async {
    await pTester.pumpWidget(
      localized(
        Scaffold(
          body: DashboardRunningBlock(
            infos: const [vClim, vOffClim],
            canPower: (_) => true,
            onPower: (_, {required on}) async => false,
          ),
        ),
      ),
    );

    await pTester.tap(find.byKey(const Key('dash-power-192.168.1.21')));
    await pTester.pump();
    expect(find.text('Chambre ne s\'est pas allumée.'), findsOneWidget);

    await pTester.tap(find.byKey(const Key('dash-power-192.168.1.20')));
    await pTester.pumpAndSettle();
    expect(find.text('Salon ne s\'est pas éteinte.'), findsOneWidget);
  });

  testWidgets('la température de la pièce dit d\'où elle vient et de quand elle date', (
    pTester,
  ) async {
    final vProbe = PlanDeviceInfo(
      kind: PlanDeviceKind.onecta,
      ref: 'o',
      name: 'Bureau',
      on: true,
      temp: 22,
      tempSource: TempSource.climProbe,
      tempAt: DateTime(2026, 12, 16, 9, 48),
    );
    await pTester.pumpWidget(
      localized(
        Scaffold(
          body: DashboardRunningBlock(infos: [vProbe], clock: () => DateTime(2026, 12, 16, 10)),
        ),
      ),
    );

    expect(find.text('22,0 °C'), findsOneWidget);
    expect(find.text('12 min'), findsOneWidget);
    expect(find.byIcon(Icons.ac_unit), findsWidgets);
    final vAge = pTester.widget<Text>(find.byKey(const Key('temp-origin-age')));
    expect(
      vAge.style?.color,
      isNot(Theme.of(pTester.element(find.text('12 min'))).colorScheme.error),
    );
  });

  testWidgets('une mesure de plus d\'une demi-heure se voit en couleur d\'alerte', (pTester) async {
    final vProbe = PlanDeviceInfo(
      kind: PlanDeviceKind.onecta,
      ref: 'o',
      name: 'Bureau',
      on: true,
      temp: 22,
      tempSource: TempSource.climProbe,
      tempAt: DateTime(2026, 12, 16, 8, 45),
    );
    await pTester.pumpWidget(
      localized(
        Scaffold(
          body: DashboardRunningBlock(infos: [vProbe], clock: () => DateTime(2026, 12, 16, 10)),
        ),
      ),
    );

    final vAge = pTester.widget<Text>(find.byKey(const Key('temp-origin-age')));
    expect(vAge.data, '75 min');
    expect(vAge.style?.color, Theme.of(pTester.element(find.text('75 min'))).colorScheme.error);
  });

  testWidgets('l\'écart entre la sonde de la clim et le capteur de la pièce se lit', (
    pTester,
  ) async {
    const vHot = PlanDeviceInfo(
      kind: PlanDeviceKind.clim,
      ref: 'h',
      name: 'Salon',
      on: true,
      temp: 25,
      target: 21,
      room: 'Salon',
    );
    const vRoomSensor = PlanDeviceInfo(
      kind: PlanDeviceKind.sensor,
      ref: 's',
      name: 'Salon',
      temp: 20,
      room: 'Salon',
    );
    await pTester.pumpWidget(
      localized(const Scaffold(body: DashboardRunningBlock(infos: [vHot, vRoomSensor]))),
    );

    expect(find.text('Sa sonde lit 25,0 °C, le capteur de la pièce 20,0 °C.'), findsOneWidget);
  });
}
