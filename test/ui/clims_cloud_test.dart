import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/house.dart';
import 'package:home/logic/onecta.dart';
import 'package:home/logic/onecta_account.dart';
import 'package:home/logic/reading.dart';
import 'package:home/net/onecta_link.dart';
import 'package:home/state/ac_controller.dart';
import 'package:home/state/house_controller.dart';
import 'package:home/state/onecta_controller.dart';
import 'package:home/state/sensors_controller.dart';
import 'package:home/storage/ac_store.dart';
import 'package:home/storage/house_store.dart';
import 'package:home/storage/onecta_store.dart';
import 'package:home/storage/sensor_store.dart';
import 'package:home/ui/ac_screen.dart';
import 'package:home/ui/debounced_setpoint.dart';

import '../support/fake_daikin.dart';
import '../support/localized.dart';

class _Link implements OnectaLink {
  final sent = <String>[];

  @override
  Future<OnectaTokens> exchangeCode(OnectaCredentials pCredentials, String pCode) async =>
      OnectaTokens(
        access: 'a',
        refresh: 'r',
        expiresAt: DateTime.now().add(const Duration(hours: 1)),
      );

  @override
  Future<OnectaTokens> refresh(OnectaCredentials pCredentials, String pRefreshToken) =>
      exchangeCode(pCredentials, '');

  @override
  Future<List<OnectaClim>> devices(String pAccessToken) async => const [
    OnectaClim(
      deviceId: 'd',
      embeddedId: 'c',
      name: 'Salon',
      on: false,
      mode: OnectaMode.heating,
      setpoint: 20,
      roomTemp: 19.5,
    ),
  ];

  @override
  Future<void> send(String pAccessToken, OnectaClim pClim, OnectaCommand pCommand) async =>
      sent.add(pCommand.characteristic);
}

OnectaData _connected({Map<String, String> pLinks = const {}}) => OnectaData(
  sensorLinks: pLinks,
  credentials: const OnectaCredentials(clientId: 'i', clientSecret: 's'),
  tokens: OnectaTokens(
    access: 'a',
    refresh: 'r',
    expiresAt: DateTime.now().add(const Duration(hours: 1)),
  ),
);

void main() {
  late OnectaController vController;
  late _Link vLink;
  Uri? vOpened;

  Future<void> show(
    WidgetTester pTester, {
    OnectaData pData = const OnectaData(),
    House pHouse = const House(),
  }) async {
    pTester.view.physicalSize = const Size(1080, 6000);
    pTester.view.devicePixelRatio = 3;
    addTearDown(pTester.view.reset);
    vLink = _Link();
    vController = OnectaController(MemoryOnectaStore(pData), vLink);
    await vController.load();
    final vAc = AcController(MemoryAcStore(), FakeDaikinLink());
    await vAc.load();
    final vSensors = SensorsController(
      MemorySensorStore([
        Sensor(
          name: 'TP357 (1A2B)',
          readings: [Reading(at: DateTime(2026, 12, 1, 8), temp: 21.5, humidity: 48)],
        ),
      ]),
    );
    await vSensors.load();
    final vHouse = HouseController(MemoryHouseStore(pHouse));
    await vHouse.load();
    await pTester.pumpWidget(
      localized(
        AcScreen(
          controller: vAc,
          sensors: vSensors,
          onecta: vController,
          house: vHouse,
          openBrowser: (pUri) async {
            vOpened = pUri;

            return true;
          },
        ),
      ),
    );
    await pTester.pumpAndSettle();
  }

  Future<void> openAccount(WidgetTester pTester) async {
    await pTester.tap(find.byKey(const Key('ac-account')));
    await pTester.pumpAndSettle();
  }

  testWidgets('saisie des identifiants puis connexion dans le navigateur', (pTester) async {
    await show(pTester);
    await openAccount(pTester);
    expect(find.byKey(const Key('onecta-connect')), findsNothing);
    await pTester.tap(find.byKey(const Key('onecta-credentials')));
    await pTester.pumpAndSettle();
    await pTester.enterText(find.byKey(const Key('onecta-id')), 'id-fictif');
    await pTester.enterText(find.byKey(const Key('onecta-secret')), 'secret-fictif');
    await pTester.tap(find.byKey(const Key('onecta-save')));
    await pTester.pumpAndSettle();
    expect(find.text('id-fictif'), findsOneWidget);
    expect(find.text('secret-fictif'), findsNothing);
    await pTester.tap(find.byKey(const Key('onecta-connect')));
    await pTester.pumpAndSettle();
    expect(vOpened?.host, 'idp.onecta.daikineurope.com');
    expect(vOpened?.queryParameters['client_id'], 'id-fictif');
    expect(find.textContaining('navigateur'), findsOneWidget);
  });

  testWidgets('compte connecté : la clim a la carte commune, la commande et le compteur', (
    pTester,
  ) async {
    await show(pTester, pData: _connected());
    expect(find.text('Salon'), findsOneWidget);
    expect(find.text('Consigne 20,0 °C'), findsOneWidget);
    expect(find.text('Température mesurée 19,5 °C'), findsOneWidget);
    await pTester.tap(find.byKey(const Key('clim-more-d/c')));
    await pTester.pump();
    expect(find.text('Consigne 20,5 °C'), findsOneWidget);
    expect(vLink.sent, isEmpty);
    await pTester.pump(onectaSetpointDelay);
    await pTester.pumpAndSettle();
    await pTester.tap(find.byKey(const Key('clim-power-d/c')));
    await pTester.pumpAndSettle();
    expect(vLink.sent, ['temperatureControl', 'onOffMode']);
    await openAccount(pTester);
    expect(find.textContaining('sur 200'), findsNWidgets(2));
    await pTester.tap(find.byKey(const Key('onecta-logout')));
    await pTester.pumpAndSettle();
    expect(find.byKey(const Key('onecta-connect')), findsOneWidget);
  });

  testWidgets('le nombre de requêtes du jour est affiché sur l\'écran des clims', (pTester) async {
    await show(pTester, pData: _connected());

    expect(find.textContaining('sur 200'), findsOneWidget);
  });

  testWidgets('une clim liée à un capteur de pièce s\'affiche sous le nom de la pièce', (
    pTester,
  ) async {
    await show(
      pTester,
      pData: _connected(pLinks: {'d/c': 'TP357 (1A2B)'}),
      pHouse: const House(places: {'TP357 (1A2B)': SensorPlace(room: 'Séjour')}),
    );

    expect(find.text('Séjour'), findsOneWidget);
    expect(find.text('Salon'), findsOneWidget);
  });

  testWidgets('les cinq modes sont proposés et changent le mode du compte', (pTester) async {
    await show(pTester, pData: _connected());

    for (final vName in ['auto', 'cool', 'heat', 'dry', 'fan']) {
      expect(find.byKey(Key('clim-mode-$vName-d/c')), findsOneWidget);
    }
    await pTester.tap(find.byKey(const Key('clim-mode-cool-d/c')));
    await pTester.pumpAndSettle();

    expect(vLink.sent, ['operationMode']);
    expect(vController.clims.single.mode, OnectaMode.cooling);
  });

  testWidgets('plusieurs appuis sur + ne font qu\'un appel, envoyé après le délai', (
    pTester,
  ) async {
    await show(pTester, pData: _connected());
    for (var vTap = 0; vTap < 4; vTap++) {
      await pTester.tap(find.byKey(const Key('clim-more-d/c')));
      await pTester.pump(const Duration(milliseconds: 300));
    }

    expect(find.text('Consigne 22,0 °C'), findsOneWidget);
    expect(vLink.sent, isEmpty);

    await pTester.pump(onectaSetpointDelay);
    await pTester.pumpAndSettle();

    expect(vLink.sent, ['temperatureControl']);
    expect(find.text('Consigne 22,0 °C'), findsOneWidget);
  });

  testWidgets('« Allumer à 21 °C » envoie la marche et la consigne, pas le mode déjà bon', (
    pTester,
  ) async {
    await show(pTester, pData: _connected());

    await pTester.tap(find.byKey(const Key('clim-quick-d/c')));
    await pTester.pumpAndSettle();

    expect(vLink.sent, ['onOffMode', 'temperatureControl']);
    expect(find.byKey(const Key('clim-quick-d/c')), findsNothing);
    expect(find.text('Consigne 21,0 °C'), findsOneWidget);
  });

  testWidgets('la consigne du bouton se règle dans le compte et change la consigne envoyée', (
    pTester,
  ) async {
    await show(pTester, pData: _connected());

    await openAccount(pTester);
    await pTester.ensureVisible(find.byKey(const Key('onecta-quick-more')));
    await pTester.tap(find.byKey(const Key('onecta-quick-more')));
    await pTester.tap(find.byKey(const Key('onecta-quick-more')));
    await pTester.pumpAndSettle();
    expect(vController.quickSetpoint, 22);
    expect(find.textContaining('Allumer à 22'), findsOneWidget);

    await pTester.tapAt(const Offset(5, 5));
    await pTester.pumpAndSettle();
    await pTester.tap(find.byKey(const Key('clim-quick-d/c')));
    await pTester.pumpAndSettle();
    expect(find.text('Consigne 22,0 °C'), findsOneWidget);
  });

  testWidgets('le capteur de la pièce se choisit aussi pour une clim du compte', (pTester) async {
    await show(pTester, pData: _connected());
    expect(vController.sensorLinks, isEmpty);

    await pTester.tap(find.byKey(const Key('clim-sensor-d/c')));
    await pTester.pumpAndSettle();
    await pTester.tap(find.byType(DropdownMenuItem<String?>).last);
    await pTester.pumpAndSettle();

    expect(vController.sensorLinks, {'d/c': 'TP357 (1A2B)'});
    expect(find.textContaining('au capteur'), findsOneWidget);
  });
}
