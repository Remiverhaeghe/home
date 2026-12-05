import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/onecta.dart';
import 'package:home/logic/onecta_account.dart';
import 'package:home/logic/reading.dart';
import 'package:home/net/onecta_link.dart';
import 'package:home/state/onecta_controller.dart';
import 'package:home/storage/onecta_store.dart';
import 'package:home/logic/ac_units.dart';
import 'package:home/state/ac_controller.dart';
import 'package:home/state/sensors_controller.dart';
import 'package:home/storage/ac_store.dart';
import 'package:home/storage/sensor_store.dart';
import 'package:home/ui/debounced_setpoint.dart';
import 'package:home/ui/ac_screen.dart';
import 'package:home/ui/sensors_screen.dart';

import '../support/fake_daikin.dart';
import '../support/localized.dart';
import '../support/menu.dart';

class _CloudLink implements OnectaLink {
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
      name: 'Chambre cloud',
      on: false,
      mode: OnectaMode.heating,
      setpoint: 20,
      roomTemp: 19,
    ),
  ];

  @override
  Future<void> send(String pAccessToken, OnectaClim pClim, OnectaCommand pCommand) async {}
}

void main() {
  const vHost = '192.168.1.20';
  late FakeDaikinLink vLink;
  late MemoryAcStore vStore;
  late AcController vController;
  late SensorsController vSensors;

  setUp(() {
    vLink = FakeDaikinLink()
      ..names[vHost] = 'Salon'
      ..states[vHost] = FakeDaikinLink.coolingAt22();
    vStore = MemoryAcStore();
    vController = AcController(vStore, vLink);
    vSensors = SensorsController(
      MemorySensorStore([
        Sensor(
          name: 'TP357 (1A2B)',
          readings: [Reading(at: DateTime(2026, 12, 1, 8), temp: 21.5, humidity: 48)],
        ),
      ]),
    );
  });

  Future<void> open(WidgetTester pTester) async {
    await vSensors.load();
    await vController.load();
    await pTester.pumpWidget(localized(AcScreen(controller: vController, sensors: vSensors)));
    await pTester.pumpAndSettle();
  }

  testWidgets('sans climatisation, l\'écran invite à en ajouter', (pTester) async {
    await open(pTester);

    expect(find.textContaining('Aucune climatisation pour l'), findsOneWidget);
  });

  testWidgets('une carte montre l\'état : marche, mode, consigne et températures', (pTester) async {
    vStore.saved = [const AcUnit(name: 'Salon', host: vHost)];

    await open(pTester);

    expect(find.text('Salon'), findsOneWidget);
    expect(pTester.widget<SwitchListTile>(find.byType(SwitchListTile)).value, isTrue);
    expect(pTester.widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Froid')).selected, isTrue);
    expect(find.text('Consigne 22,0 °C'), findsOneWidget);
    expect(find.text('Température mesurée 23,5 °C'), findsOneWidget);
    expect(find.text('Extérieur 8,0 °C'), findsOneWidget);
  });

  testWidgets('une climatisation injoignable le dit', (pTester) async {
    vStore.saved = [const AcUnit(name: 'Salon', host: vHost)];
    vLink.unreachable.add(vHost);

    await open(pTester);

    expect(find.text('Injoignable'), findsOneWidget);
    expect(find.byType(SwitchListTile), findsNothing);
  });

  testWidgets('couper, changer de mode et de consigne envoient les commandes', (pTester) async {
    vStore.saved = [const AcUnit(name: 'Salon', host: vHost)];
    await open(pTester);

    await pTester.tap(find.byType(Switch));
    await pTester.pumpAndSettle();
    expect(vLink.written.last.$2.power, isFalse);

    await pTester.tap(find.text('Chaud'));
    await pTester.pumpAndSettle();
    expect(vLink.written.last.$2.modeCode, '4');

    await pTester.tap(find.byTooltip('Monter la consigne'));
    await pTester.pump(setpointDelay);
    await pTester.pumpAndSettle();
    expect(vLink.written.last.$2.setpoint, '22.5');

    await pTester.tap(find.byTooltip('Baisser la consigne'));
    await pTester.pump(setpointDelay);
    await pTester.pumpAndSettle();
    expect(vLink.written.last.$2.setpoint, '22.0');
  });

  testWidgets('plusieurs appuis sur la consigne ne font qu\'une écriture', (pTester) async {
    vStore.saved = [const AcUnit(name: 'Salon', host: vHost)];
    await open(pTester);
    final vBefore = vLink.written.length;

    for (var vTap = 0; vTap < 3; vTap++) {
      await pTester.tap(find.byTooltip('Monter la consigne'));
      await pTester.pump(const Duration(milliseconds: 200));
    }
    expect(find.text('Consigne 23,5 °C'), findsOneWidget);
    expect(vLink.written.length, vBefore);

    await pTester.pump(setpointDelay);
    await pTester.pumpAndSettle();

    expect(vLink.written.length, vBefore + 1);
    expect(vLink.written.last.$2.setpoint, '23.5');
  });

  testWidgets('une commande refusée le dit', (pTester) async {
    vStore.saved = [const AcUnit(name: 'Salon', host: vHost)];
    await open(pTester);
    vLink.refuseWrites = true;

    await pTester.tap(find.byType(Switch));
    await pTester.pumpAndSettle();

    expect(find.text('La climatisation n\'a pas pris la commande.'), findsOneWidget);
  });

  testWidgets('en mode sec, la consigne est absente et le mode affiché', (pTester) async {
    vStore.saved = [const AcUnit(name: 'Salon', host: vHost)];
    vLink.states[vHost] = DaikinStateDry.build();

    await open(pTester);

    expect(find.text('Pas de consigne dans ce mode'), findsOneWidget);
    expect(find.widgetWithText(ChoiceChip, 'Sec'), findsOneWidget);
  });

  testWidgets('relier un capteur affiche sa dernière mesure', (pTester) async {
    vStore.saved = [const AcUnit(name: 'Salon', host: vHost)];
    await open(pTester);
    expect(find.textContaining('au capteur'), findsNothing);

    await pTester.tap(find.byType(DropdownButton<String?>));
    await pTester.pumpAndSettle();
    await pTester.tap(find.text('TP357 (1A2B)').last);
    await pTester.pumpAndSettle();

    expect(vStore.saved.single.sensorName, 'TP357 (1A2B)');
    expect(find.text('21,5 °C et 48,0 % au capteur'), findsOneWidget);
  });

  testWidgets('retirer demande confirmation', (pTester) async {
    vStore.saved = [const AcUnit(name: 'Salon', host: vHost)];
    await open(pTester);

    await pTester.tap(find.byTooltip('Retirer'));
    await pTester.pumpAndSettle();
    expect(find.text('Retirer « Salon » de la liste ?'), findsOneWidget);
    await pTester.tap(find.text('Annuler'));
    await pTester.pumpAndSettle();
    expect(vController.units, hasLength(1));

    await pTester.tap(find.byTooltip('Retirer'));
    await pTester.pumpAndSettle();
    await pTester.tap(find.widgetWithText(FilledButton, 'Retirer'));
    await pTester.pumpAndSettle();
    expect(vController.units, isEmpty);
  });

  testWidgets('ajouter par adresse', (pTester) async {
    await open(pTester);

    await pTester.tap(find.text('Ajouter par adresse'));
    await pTester.pumpAndSettle();
    await pTester.enterText(find.byType(TextField).first, vHost);
    await pTester.tap(find.text('Enregistrer'));
    await pTester.pumpAndSettle();

    expect(vController.units.single.name, 'Salon');
    expect(find.text('Salon'), findsOneWidget);
  });

  testWidgets('tester un module dit s\'il répond, sans l\'ajouter', (pTester) async {
    await open(pTester);

    await pTester.tap(find.text('Ajouter par adresse'));
    await pTester.pumpAndSettle();
    await pTester.enterText(find.byType(TextField).first, vHost);
    await pTester.tap(find.byKey(const Key('probe-module')));
    await pTester.pumpAndSettle();

    expect(find.textContaining('le module répond'), findsOneWidget);
    expect(find.textContaining('le module est compatible'), findsOneWidget);
    expect(vController.units, isEmpty);
  });

  testWidgets('un module qui ne répond pas est signalé avec le motif', (pTester) async {
    await open(pTester);

    await pTester.tap(find.text('Ajouter par adresse'));
    await pTester.pumpAndSettle();
    await pTester.enterText(find.byType(TextField).first, '192.168.1.99');
    await pTester.tap(find.byKey(const Key('probe-module')));
    await pTester.pumpAndSettle();

    expect(find.textContaining('pas de réponse utilisable (injoignable)'), findsOneWidget);
    expect(find.textContaining('lecture impossible (injoignable)'), findsOneWidget);
  });

  testWidgets('une adresse refusée est expliquée', (pTester) async {
    await open(pTester);

    await pTester.tap(find.text('Ajouter par adresse'));
    await pTester.pumpAndSettle();
    await pTester.enterText(find.byType(TextField).first, '8.8.8.8');
    await pTester.tap(find.text('Enregistrer'));
    await pTester.pumpAndSettle();

    expect(find.textContaining('pas sur un réseau de maison'), findsOneWidget);
    expect(vController.units, isEmpty);
  });

  testWidgets('annuler l\'ajout ne fait rien', (pTester) async {
    await open(pTester);

    await pTester.tap(find.text('Ajouter par adresse'));
    await pTester.pumpAndSettle();
    await pTester.tap(find.text('Annuler'));
    await pTester.pumpAndSettle();

    expect(vController.units, isEmpty);
  });

  testWidgets('la recherche propose les modules trouvés', (pTester) async {
    vLink.found.add(vHost);
    await open(pTester);

    await pTester.tap(find.byTooltip('Chercher sur le réseau'));
    await pTester.pumpAndSettle();
    await pTester.tap(find.text(vHost));
    await pTester.pumpAndSettle();

    expect(vController.units.single.host, vHost);
  });

  testWidgets('une recherche sans résultat le dit', (pTester) async {
    await open(pTester);

    await pTester.tap(find.byTooltip('Chercher sur le réseau'));
    await pTester.pumpAndSettle();

    expect(find.textContaining('Aucune climatisation trouvée'), findsOneWidget);
  });

  testWidgets('la recherche ne propose pas une climatisation déjà connue', (pTester) async {
    vStore.saved = [const AcUnit(name: 'Salon', host: vHost)];
    vLink.found.add(vHost);
    await open(pTester);

    await pTester.tap(find.byTooltip('Chercher sur le réseau'));
    await pTester.pumpAndSettle();

    expect(find.textContaining('Aucune climatisation trouvée'), findsOneWidget);
  });

  testWidgets('le bouton des capteurs ouvre les climatisations quand elles sont fournies', (
    pTester,
  ) async {
    await pTester.pumpWidget(
      localized(SensorsScreen(controller: vSensors, acController: vController)),
    );

    await openMenuEntry(pTester, 'Climatisations');
    await pTester.pumpAndSettle();

    expect(find.textContaining('Aucune climatisation pour l'), findsOneWidget);
  });

  testWidgets('sans climatisations fournies, le bouton n\'apparaît pas', (pTester) async {
    await pTester.pumpWidget(localized(SensorsScreen(controller: vSensors)));

    expect(await menuHas(pTester, 'Climatisations'), isFalse);
  });

  group('avec le compte Onecta', () {
    Future<OnectaController> openWithAccount(
      WidgetTester pTester, {
      required bool pConnected,
    }) async {
      pTester.view.physicalSize = const Size(1080, 6000);
      pTester.view.devicePixelRatio = 3;
      addTearDown(pTester.view.reset);
      final vOnecta = OnectaController(
        MemoryOnectaStore(
          OnectaData(
            credentials: const OnectaCredentials(clientId: 'i', clientSecret: 's'),
            tokens: pConnected
                ? OnectaTokens(
                    access: 'a',
                    refresh: 'r',
                    expiresAt: DateTime.now().add(const Duration(hours: 1)),
                  )
                : null,
          ),
        ),
        _CloudLink(),
      );
      await vOnecta.load();
      await vSensors.load();
      await vController.load();
      await pTester.pumpWidget(
        localized(AcScreen(controller: vController, sensors: vSensors, onecta: vOnecta)),
      );
      await pTester.pumpAndSettle();

      return vOnecta;
    }

    testWidgets('les clims du compte s\'affichent à la suite de celles de la maison', (
      pTester,
    ) async {
      vStore.saved = [const AcUnit(name: 'Salon', host: vHost)];
      await openWithAccount(pTester, pConnected: true);

      expect(find.text('Salon'), findsOneWidget);
      expect(find.text('Compte Daikin Onecta'), findsOneWidget);
      expect(find.text('Chambre cloud'), findsOneWidget);
    });

    testWidgets('compte non connecté : l\'écran propose de le connecter', (pTester) async {
      await openWithAccount(pTester, pConnected: false);

      expect(find.textContaining('Connecte ton compte Daikin'), findsOneWidget);
      await pTester.ensureVisible(find.byKey(const Key('ac-cloud-manage')));
      await pTester.tap(find.byKey(const Key('ac-cloud-manage')));
      await pTester.pumpAndSettle();
      expect(find.byKey(const Key('onecta-credentials')), findsOneWidget);
    });

    testWidgets('« Ajouter » propose l\'adresse ou le compte', (pTester) async {
      await openWithAccount(pTester, pConnected: false);

      await pTester.tap(find.text('Ajouter'));
      await pTester.pumpAndSettle();
      expect(find.byKey(const Key('ac-add-address')), findsOneWidget);
      await pTester.tap(find.byKey(const Key('ac-add-account')));
      await pTester.pumpAndSettle();
      expect(find.byKey(const Key('onecta-credentials')), findsOneWidget);
    });

    testWidgets('par adresse, la saisie de l\'adresse s\'ouvre', (pTester) async {
      await openWithAccount(pTester, pConnected: false);

      await pTester.tap(find.text('Ajouter'));
      await pTester.pumpAndSettle();
      await pTester.tap(find.byKey(const Key('ac-add-address')));
      await pTester.pumpAndSettle();
      expect(find.text('Adresse du module (192.168.x.x)'), findsOneWidget);
    });
  });
}
