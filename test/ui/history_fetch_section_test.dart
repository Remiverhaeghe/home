import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/state/sensors_controller.dart';
import 'package:home/storage/sensor_store.dart';
import 'package:home/ui/history_fetch_section.dart';

import '../support/fake_link.dart';
import '../support/localized.dart';

void main() {
  Future<void> settle(WidgetTester pTester) async {
    await pTester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await pTester.pump();
    await pTester.pump();
  }

  Future<(FakeTp357Link, SensorsController)> open(WidgetTester pTester) async {
    final vLink = FakeTp357Link();
    final vSensors = SensorsController(MemorySensorStore());
    await pTester.pumpWidget(
      localized(
        Scaffold(
          body: HistoryFetchSection(
            link: vLink,
            device: (id: 'x', name: 'TP357S (1234)'),
            controller: vSensors,
            clock: () => DateTime(2026, 12, 12, 13, 47, 20),
          ),
        ),
      ),
    );

    return (vLink, vSensors);
  }

  testWidgets('le bouton lance le relevé, montre l\'avancement puis ajoute l\'historique', (
    pTester,
  ) async {
    final (vLink, vSensors) = await open(pTester);

    await pTester.tap(find.byKey(const Key('history-fetch')));
    await pTester.pump();
    vLink.historyLines
      ..add('fenêtre 28800 minutes')
      ..add('notification cc cc 01 81 51 01 00 c9 00 2c c8 00 2c c7 00 2b c8 00 2b c8')
      ..add('notification be 00 28 be 00 28 bd 00 29 bd 00 29 bc 00 29 bc 00 2a aa 00');
    await pTester.pump();

    expect(vLink.historyProbed.single.$2, [28800, 1440, 60]);
    expect(find.byKey(const Key('history-fetch-progress')), findsOneWidget);
    expect(find.textContaining('2 trames reçues'), findsOneWidget);
    expect(
      pTester.widget<OutlinedButton>(find.byKey(const Key('history-fetch'))).onPressed,
      isNull,
    );

    vLink.historyLines.add('relevé terminé');
    await settle(pTester);

    expect(find.byKey(const Key('history-fetch-progress')), findsNothing);
    expect(find.textContaining('ajoutés'), findsOneWidget);
    final vSensor = vSensors.sensors.firstWhere((pSensor) => pSensor.name == 'TP357S (1234)');
    expect(vSensor.readings, isNotEmpty);
  });

  testWidgets('un relevé terminé sans trame dit que le capteur n\'a rien renvoyé', (pTester) async {
    final (vLink, vSensors) = await open(pTester);

    await pTester.tap(find.byKey(const Key('history-fetch')));
    await pTester.pump();
    vLink.historyLines.add('relevé terminé');
    await settle(pTester);

    expect(find.textContaining('aucun historique'), findsOneWidget);
    expect(vSensors.sensors, isEmpty);
  });

  testWidgets('un relevé interrompu le dit et laisse recommencer', (pTester) async {
    final (vLink, _) = await open(pTester);

    await pTester.tap(find.byKey(const Key('history-fetch')));
    await pTester.pump();
    vLink.historyLines.add('relevé interrompu : timeout');
    await settle(pTester);

    expect(find.textContaining('Récupération interrompue'), findsOneWidget);
    expect(
      pTester.widget<OutlinedButton>(find.byKey(const Key('history-fetch'))).onPressed,
      isNotNull,
    );
  });
}
