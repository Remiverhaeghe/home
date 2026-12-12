import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/onecta.dart';
import 'package:home/logic/onecta_account.dart';
import 'package:home/logic/onecta_fan_controls.dart';
import 'package:home/net/onecta_link.dart';
import 'package:home/state/onecta_controller.dart';
import 'package:home/storage/onecta_store.dart';
import 'package:home/ui/onecta_fan_section.dart';

import '../support/localized.dart';

class _Link implements OnectaLink {
  @override
  Future<OnectaTokens> exchangeCode(OnectaCredentials pCredentials, String pCode) =>
      throw UnimplementedError();

  @override
  Future<OnectaTokens> refresh(OnectaCredentials pCredentials, String pRefreshToken) =>
      throw UnimplementedError();

  @override
  Future<List<OnectaClim>> devices(String pAccessToken) => throw UnimplementedError();

  @override
  Future<void> send(String pAccessToken, OnectaClim pClim, OnectaCommand pCommand) =>
      throw UnimplementedError();
}

OnectaClim _clim({bool pOn = true, bool pSettable = true, bool pHorizontal = true}) => OnectaClim(
  deviceId: 'd',
  embeddedId: 'climateControl',
  name: 'Salon',
  on: pOn,
  mode: OnectaMode.cooling,
  fan: {
    'cooling': OnectaFanSettings(
      speed: OnectaFanChoice(value: 'fixed', values: const ['auto', 'fixed'], settable: pSettable),
      level: const OnectaFanLevel(value: 3, min: 1, max: 5, step: 1, settable: true),
      horizontal: pHorizontal
          ? OnectaFanChoice(value: 'stop', values: const ['stop', 'swing'], settable: pSettable)
          : null,
    ),
  },
);

void main() {
  final vController = OnectaController(MemoryOnectaStore(), _Link());

  Future<void> show(WidgetTester pTester, OnectaClim pClim) => pTester.pumpWidget(
    localized(
      Scaffold(
        body: SingleChildScrollView(
          child: OnectaFanControls(clim: pClim, controller: vController),
        ),
      ),
    ),
  );

  testWidgets('les réglages annoncés sont proposés, avec le niveau du mode fixe', (pTester) async {
    final vClim = _clim();
    await show(pTester, vClim);

    expect(find.byKey(Key('fan-speed-auto-${vClim.key}')), findsOneWidget);
    expect(find.byKey(Key('fan-speed-fixed-${vClim.key}')), findsOneWidget);
    expect(find.byKey(Key('fan-horizontal-swing-${vClim.key}')), findsOneWidget);
    expect(find.byKey(Key('fan-level-${vClim.key}')), findsOneWidget);
    expect(find.text('Niveau 3'), findsOneWidget);
    expect(find.byKey(Key('fan-vertical-swing-${vClim.key}')), findsNothing);
  });

  testWidgets('une unité sans flux d\'air horizontal n\'en montre pas', (pTester) async {
    final vClim = _clim(pHorizontal: false);
    await show(pTester, vClim);

    expect(find.byKey(Key('fan-horizontal-swing-${vClim.key}')), findsNothing);
  });

  testWidgets('rien n\'est montré quand la clim est éteinte ou que rien n\'est modifiable', (
    pTester,
  ) async {
    final vOff = _clim(pOn: false);
    await show(pTester, vOff);
    expect(find.byKey(Key('fan-${vOff.key}')), findsNothing);

    final vLocked = _clim(pSettable: false);
    final vNoLevel = OnectaClim(
      deviceId: 'd',
      embeddedId: 'x',
      name: 'Salle',
      on: true,
      mode: OnectaMode.cooling,
      fan: {'cooling': vLocked.fan['cooling']!},
    );
    await show(pTester, vNoLevel);
    expect(find.byKey(Key('fan-${vNoLevel.key}')), findsNothing);
  });

  testWidgets('un appui sans connexion au compte dit que la clim n\'a pas pris la commande', (
    pTester,
  ) async {
    final vClim = _clim();
    await show(pTester, vClim);

    await pTester.tap(find.byKey(Key('fan-speed-auto-${vClim.key}')));
    await pTester.pump();
    await pTester.pump();

    expect(find.text('La climatisation n\'a pas pris la commande.'), findsOneWidget);
  });
}
