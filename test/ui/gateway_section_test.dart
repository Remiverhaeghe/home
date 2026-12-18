import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/gateway.dart';
import 'package:home/net/gateway_link.dart';
import 'package:home/storage/gateway_store.dart';
import 'package:home/ui/gateway_section.dart';

import '../support/localized.dart';

class _StatusLink implements GatewayLink {
  _StatusLink({this.fails = false});

  final bool fails;

  @override
  Future<String> readings(Gateway pGateway, DateTime pSince) async => '{"readings": []}';

  @override
  Future<String> status(Gateway pGateway) async {
    if (fails) {
      throw const GatewayLinkException('jeton refusé par la passerelle');
    }

    return '{"version": 1, "capteurs": [{"sensor": "A"}, {"sensor": "B"}]}';
  }
}

void main() {
  testWidgets('régler la passerelle puis la tester', (pTester) async {
    final vStore = MemoryGatewayStore();
    await pTester.pumpWidget(
      localized(
        Scaffold(
          body: GatewaySection(store: vStore, link: _StatusLink()),
        ),
      ),
    );
    await pTester.pumpAndSettle();

    expect(find.text('Pas de passerelle réglée.'), findsOneWidget);
    expect(find.byKey(const Key('gateway-test')), findsNothing);

    await pTester.tap(find.byKey(const Key('gateway-edit')));
    await pTester.pumpAndSettle();
    await pTester.enterText(find.byKey(const Key('gateway-host')), '8.8.8.8');
    await pTester.enterText(find.byKey(const Key('gateway-token')), 'abcdefgh');
    await pTester.pump();
    expect(find.byKey(const Key('gateway-invalid')), findsOneWidget);
    await pTester.enterText(find.byKey(const Key('gateway-host')), '192.168.1.40');
    await pTester.pump();
    await pTester.tap(find.byKey(const Key('gateway-save')));
    await pTester.pumpAndSettle();

    expect(vStore.saved.host, '192.168.1.40');
    expect(find.text('Réglée, aucune reprise pour l\'instant.'), findsOneWidget);

    await pTester.tap(find.byKey(const Key('gateway-test')));
    await pTester.pumpAndSettle();
    expect(find.text('La passerelle répond : 2 capteurs relevés.'), findsOneWidget);
  });

  testWidgets('un refus de la passerelle est dit', (pTester) async {
    final vStore = MemoryGatewayStore(
      Gateway(host: '192.168.1.40', token: 'abcdefgh', lastSync: DateTime(2026, 12, 18, 9, 5)),
    );
    await pTester.pumpWidget(
      localized(
        Scaffold(
          body: GatewaySection(store: vStore, link: _StatusLink(fails: true)),
        ),
      ),
    );
    await pTester.pumpAndSettle();

    expect(find.textContaining('Dernière reprise le'), findsOneWidget);
    await pTester.tap(find.byKey(const Key('gateway-test')));
    await pTester.pumpAndSettle();
    expect(find.text('Pas de réponse : jeton refusé par la passerelle.'), findsOneWidget);
  });

  testWidgets('le dernier tour de la passerelle est dit, la passerelle muette en alerte', (
    pTester,
  ) async {
    final vNow = DateTime(2026, 12, 18, 12);
    final vStore = MemoryGatewayStore(
      Gateway(
        host: '192.168.1.40',
        token: 'abcdefgh',
        lastSync: vNow,
        state: const GatewayState(heard: 3, total: 4),
      ),
    );
    await pTester.pumpWidget(
      localized(
        Scaffold(
          body: GatewaySection(store: vStore, link: _StatusLink()),
        ),
      ),
    );
    await pTester.pumpAndSettle();
    expect(find.text('Au dernier tour : 3 capteur(s) entendu(s) sur 4.'), findsOneWidget);

    vStore.saved = Gateway(
      host: '192.168.1.40',
      token: 'abcdefgh',
      lastSync: vNow,
      state: const GatewayState(heard: 0, total: 4),
    );
    await pTester.pumpWidget(
      localized(
        Scaffold(
          body: GatewaySection(key: UniqueKey(), store: vStore, link: _StatusLink()),
        ),
      ),
    );
    await pTester.pumpAndSettle();
    expect(find.byKey(const Key('gateway-heard')), findsOneWidget);
    expect(find.textContaining('n\'entend plus aucun capteur'), findsOneWidget);
  });
}
