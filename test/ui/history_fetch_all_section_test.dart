import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/state/sensors_controller.dart';
import 'package:home/storage/sensor_store.dart';
import 'package:home/ui/history_fetch_all_section.dart';

import '../support/fake_link.dart';
import '../support/localized.dart';

void main() {
  Future<void> settle(WidgetTester pTester) async {
    await pTester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await pTester.pump();
    await pTester.pump();
  }

  const vFrame1 = 'notification cc cc 01 81 51 01 00 c9 00 2c c8 00 2c c7 00 2b c8 00 2b c8';
  const vFrame2 = 'notification be 00 28 be 00 28 bd 00 29 bd 00 29 bc 00 29 bc 00 2a aa 00';

  Future<(FakeTp357Link, SensorsController)> open(
    WidgetTester pTester,
    List<({String id, String name})> pDevices,
  ) async {
    final vLink = FakeTp357Link();
    final vSensors = SensorsController(MemorySensorStore());
    await pTester.pumpWidget(
      localized(
        Scaffold(
          body: HistoryFetchAllSection(
            link: vLink,
            devices: pDevices,
            controller: vSensors,
            clock: () => DateTime(2026, 12, 12, 13, 47, 20),
          ),
        ),
      ),
    );

    return (vLink, vSensors);
  }

  testWidgets('avec un seul TP357S, la section ne s\'affiche pas', (pTester) async {
    await open(pTester, [(id: 'a', name: 'TP357S (1111)')]);

    expect(find.byKey(const Key('history-fetch-all')), findsNothing);
  });

  testWidgets('les capteurs se relèvent l\'un après l\'autre, avec un bilan chacun', (
    pTester,
  ) async {
    final (vLink, vSensors) = await open(pTester, [
      (id: 'a', name: 'TP357S (1111)'),
      (id: 'b', name: 'TP357S (2222)'),
      (id: 'c', name: 'TP357 (3333)'),
    ]);

    await pTester.tap(find.byKey(const Key('history-fetch-all')));
    await pTester.pump();

    expect(vLink.historyProbed.map((pCall) => pCall.$1), ['a']);
    expect(find.textContaining('Capteur 1 sur 2'), findsOneWidget);

    vLink.historyLines
      ..add('fenêtre 28800 minutes')
      ..add(vFrame1)
      ..add(vFrame2)
      ..add('relevé terminé');
    await settle(pTester);

    expect(vLink.historyProbed.map((pCall) => pCall.$1), ['a', 'b']);
    expect(find.textContaining('Capteur 2 sur 2'), findsOneWidget);
    expect(find.textContaining('TP357S (1111) : '), findsOneWidget);

    vLink.historyLines.add('relevé interrompu : timeout');
    await settle(pTester);

    expect(find.textContaining('TP357S (2222) : récupération interrompue'), findsOneWidget);
    expect(find.byKey(const Key('history-fetch-all-progress')), findsNothing);
    expect(
      vSensors.sensors.where((pSensor) => pSensor.name == 'TP357S (1111)').single.readings,
      isNotEmpty,
    );
  });
}
