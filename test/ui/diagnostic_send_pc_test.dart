import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/pc_bridge.dart';
import 'package:home/storage/pc_bridge_store.dart';
import 'package:home/ui/diagnostic_screen.dart';

import '../support/fake_link.dart';
import '../support/fake_pc_link.dart';
import '../support/localized.dart';

void main() {
  testWidgets('les trames reçues partent sur le PC dans un fichier daté', (pTester) async {
    final vLink = FakeTp357Link();
    final vPc = FakePcLink();
    await pTester.pumpWidget(
      localized(
        DiagnosticScreen(
          link: vLink,
          device: (id: 'x', name: 'TP357S (1234)'),
          bridge: MemoryPcBridgeStore(const PcBridge(host: '192.168.1.20', token: 'abcdefgh')),
          pcLink: vPc,
          clock: () => DateTime(2026, 12, 7, 14, 5, 9),
        ),
      ),
    );

    expect(find.byKey(const Key('diagnostic-send-pc')), findsNothing);

    await pTester.tap(find.text('Demander l\'historique'));
    await pTester.pump();
    vLink.historyFrames
      ..add([0xA7, 0x01, 0x00, 0x00, 0xC8, 0x00, 0x32])
      ..add([0xA7, 0x01, 0x00, 0x01]);
    await pTester.pump();
    await pTester.tap(find.byKey(const Key('diagnostic-send-pc')));
    await pTester.pumpAndSettle();

    expect(vPc.sent, hasLength(1));
    expect(vPc.sent.single.$2, 'home-tp357-day-20261207-140509.txt');
    final vText = utf8.decode(vPc.sent.single.$3);
    expect(vText, contains('capteur : TP357S (1234)'));
    expect(vText, contains('trames : 2'));
    expect(vText, contains('a7 01 00 00 c8 00 32'));
    expect(find.text('Rapport déposé sur le PC.'), findsOneWidget);
  });
}
