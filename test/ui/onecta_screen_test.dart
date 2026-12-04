import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/onecta.dart';
import 'package:home/logic/onecta_account.dart';
import 'package:home/net/onecta_link.dart';
import 'package:home/state/onecta_controller.dart';
import 'package:home/storage/onecta_store.dart';
import 'package:home/ui/onecta_screen.dart';
import 'package:home/ui/onecta_setpoint_row.dart';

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

void main() {
  late OnectaController vController;
  late _Link vLink;
  Uri? vOpened;

  Future<void> show(WidgetTester pTester, {OnectaData pData = const OnectaData()}) async {
    pTester.view.physicalSize = const Size(1080, 6000);
    pTester.view.devicePixelRatio = 3;
    addTearDown(pTester.view.reset);
    vLink = _Link();
    vController = OnectaController(MemoryOnectaStore(pData), vLink);
    await vController.load();
    await pTester.pumpWidget(
      localized(
        OnectaScreen(
          controller: vController,
          openBrowser: (pUri) async {
            vOpened = pUri;

            return true;
          },
        ),
      ),
    );
    await pTester.pumpAndSettle();
  }

  testWidgets('saisie des identifiants puis connexion dans le navigateur', (pTester) async {
    await show(pTester);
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

  testWidgets('compte connecté : climatisation, commande et compteur', (pTester) async {
    await show(
      pTester,
      pData: OnectaData(
        credentials: const OnectaCredentials(clientId: 'i', clientSecret: 's'),
        tokens: OnectaTokens(
          access: 'a',
          refresh: 'r',
          expiresAt: DateTime.now().add(const Duration(hours: 1)),
        ),
      ),
    );
    expect(find.text('Salon'), findsOneWidget);
    expect(find.text('Consigne 20 °C'), findsOneWidget);
    await pTester.tap(find.byKey(const Key('onecta-more-d/c')));
    await pTester.pump();
    expect(find.text('Consigne 20,5 °C'), findsOneWidget);
    expect(vLink.sent, isEmpty);
    await pTester.pump(onectaSetpointDelay);
    await pTester.pumpAndSettle();
    await pTester.tap(find.byKey(const Key('onecta-power-d/c')));
    await pTester.pumpAndSettle();
    expect(vLink.sent, ['temperatureControl', 'onOffMode']);
    expect(find.textContaining('sur 200'), findsOneWidget);
    await pTester.tap(find.byKey(const Key('onecta-logout')));
    await pTester.pumpAndSettle();
    expect(find.byKey(const Key('onecta-connect')), findsOneWidget);
  });

  testWidgets('plusieurs appuis sur + ne font qu\'un appel, envoyé après le délai', (
    pTester,
  ) async {
    await show(
      pTester,
      pData: OnectaData(
        credentials: const OnectaCredentials(clientId: 'i', clientSecret: 's'),
        tokens: OnectaTokens(
          access: 'a',
          refresh: 'r',
          expiresAt: DateTime.now().add(const Duration(hours: 1)),
        ),
      ),
    );
    for (var vTap = 0; vTap < 4; vTap++) {
      await pTester.tap(find.byKey(const Key('onecta-more-d/c')));
      await pTester.pump(const Duration(milliseconds: 300));
    }

    expect(find.text('Consigne 22 °C'), findsOneWidget);
    expect(vLink.sent, isEmpty);

    await pTester.pump(onectaSetpointDelay);
    await pTester.pumpAndSettle();

    expect(vLink.sent, ['temperatureControl']);
    expect(find.text('Consigne 22 °C'), findsOneWidget);
  });

  testWidgets('« Allumer à 21 °C » envoie la marche et la consigne, pas le mode déjà bon', (
    pTester,
  ) async {
    await show(
      pTester,
      pData: OnectaData(
        credentials: const OnectaCredentials(clientId: 'i', clientSecret: 's'),
        tokens: OnectaTokens(
          access: 'a',
          refresh: 'r',
          expiresAt: DateTime.now().add(const Duration(hours: 1)),
        ),
      ),
    );

    await pTester.tap(find.byKey(const Key('onecta-quick-d/c')));
    await pTester.pumpAndSettle();

    expect(vLink.sent, ['onOffMode', 'temperatureControl']);
    expect(find.byKey(const Key('onecta-quick-d/c')), findsNothing);
    expect(find.text('Consigne 21 °C'), findsNWidgets(2));
  });

  testWidgets('la consigne du bouton se règle et change la consigne envoyée', (pTester) async {
    await show(
      pTester,
      pData: OnectaData(
        credentials: const OnectaCredentials(clientId: 'i', clientSecret: 's'),
        tokens: OnectaTokens(
          access: 'a',
          refresh: 'r',
          expiresAt: DateTime.now().add(const Duration(hours: 1)),
        ),
      ),
    );

    await pTester.ensureVisible(find.byKey(const Key('onecta-quick-more')));
    await pTester.tap(find.byKey(const Key('onecta-quick-more')));
    await pTester.tap(find.byKey(const Key('onecta-quick-more')));
    await pTester.pumpAndSettle();
    expect(vController.quickSetpoint, 22);
    expect(find.textContaining('Allumer à 22'), findsOneWidget);

    await pTester.tap(find.byKey(const Key('onecta-quick-d/c')));
    await pTester.pumpAndSettle();
    expect(find.text('Consigne 22 °C'), findsNWidgets(2));
  });
}
