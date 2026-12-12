import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/pc_bridge.dart';
import 'package:home/state/sensors_controller.dart';
import 'package:home/storage/background_files.dart';
import 'package:home/storage/pc_bridge_store.dart';
import 'package:home/storage/sensor_store.dart';
import 'package:home/ui/diagnostic_screen.dart';

import '../support/fake_link.dart';
import '../support/fake_pc_link.dart';
import '../support/localized.dart';

void main() {
  testWidgets('le relevé du protocole s\'affiche puis part sur le PC', (pTester) async {
    final vLink = FakeTp357Link();
    final vPc = FakePcLink();
    await pTester.pumpWidget(
      localized(
        DiagnosticScreen(
          link: vLink,
          device: (id: 'x', name: 'TP357S (1234)'),
          bridge: MemoryPcBridgeStore(const PcBridge(host: '192.168.1.20', token: 'abcdefgh')),
          pcLink: vPc,
          clock: () => DateTime(2026, 12, 12, 13, 1, 2),
        ),
      ),
    );

    expect(find.byKey(const Key('diagnostic-probe-send')), findsNothing);

    await pTester.tap(find.byKey(const Key('diagnostic-probe')));
    await pTester.pump();
    vLink.probeLines
      ..add('service 00010203, caractéristique 2b11 : écriture sans réponse')
      ..add('notification 2b10 : c2 00 00 c9 00 2c 2c');
    await pTester.pump();

    expect(vLink.probed, ['x']);
    expect(find.textContaining('écriture sans réponse'), findsOneWidget);

    // La barre de progression anime l'écran tant que le relevé tourne
    vLink.probeLines.add('relevé terminé');
    await pTester.pump();
    await pTester.tap(find.byKey(const Key('diagnostic-probe-send')));
    await pTester.pumpAndSettle();

    expect(vPc.sent, hasLength(1));
    expect(vPc.sent.single.$2, 'home-tp357-sonde-20261212-130102.txt');
    final vText = utf8.decode(vPc.sent.single.$3);
    expect(vText, contains('capteur : TP357S (1234)'));
    expect(vText, contains('lignes : 3'));
    expect(vText, contains('notification 2b10 : c2 00 00 c9 00 2c 2c'));
  });

  testWidgets('le relevé de l\'historique TP357S demande les trois fenêtres', (pTester) async {
    final vLink = FakeTp357Link();
    await pTester.pumpWidget(
      localized(DiagnosticScreen(link: vLink, device: (id: 'x', name: 'TP357S (1234)'))),
    );

    await pTester.tap(find.byKey(const Key('diagnostic-probe-history')));
    await pTester.pump();
    vLink.historyLines.add('historique cc cc 01 09');
    await pTester.pump();

    expect(vLink.historyProbed.single.$2, [28800, 1440, 60]);
    expect(find.text('historique cc cc 01 09'), findsOneWidget);
  });

  testWidgets('l\'état du relevé passe de en cours à terminé', (pTester) async {
    final vLink = FakeTp357Link();
    await pTester.pumpWidget(
      localized(DiagnosticScreen(link: vLink, device: (id: 'x', name: 'TP357S (1234)'))),
    );

    expect(find.byKey(const Key('diagnostic-probe-status')), findsNothing);

    await pTester.tap(find.byKey(const Key('diagnostic-probe-history')));
    await pTester.pump();
    vLink.historyLines
      ..add('notification cc cc 01 81')
      ..add('notification 01 02');
    await pTester.pump();

    expect(find.byKey(const Key('diagnostic-probe-progress')), findsOneWidget);
    expect(find.textContaining('Relevé en cours'), findsOneWidget);
    expect(find.textContaining('2 trames'), findsOneWidget);
    final vBlocked = pTester.widget<OutlinedButton>(
      find.byKey(const Key('diagnostic-probe-history')),
    );
    expect(vBlocked.onPressed, isNull);

    vLink.historyLines.add('relevé terminé');
    await pTester.pump();

    expect(find.byKey(const Key('diagnostic-probe-progress')), findsNothing);
    expect(find.textContaining('Relevé terminé'), findsOneWidget);
  });

  testWidgets('un relevé interrompu le dit', (pTester) async {
    final vLink = FakeTp357Link();
    await pTester.pumpWidget(
      localized(DiagnosticScreen(link: vLink, device: (id: 'x', name: 'TP357S (1234)'))),
    );

    await pTester.tap(find.byKey(const Key('diagnostic-probe')));
    await pTester.pump();
    vLink.probeLines.add('relevé interrompu : timeout');
    await pTester.pump();

    expect(find.textContaining('Relevé interrompu'), findsOneWidget);
  });

  testWidgets('l\'historique reçu s\'ajoute aux relevés du capteur', (pTester) async {
    final vLink = FakeTp357Link();
    final vSensors = SensorsController(MemorySensorStore());
    await pTester.pumpWidget(
      localized(
        DiagnosticScreen(
          link: vLink,
          device: (id: 'x', name: 'TP357S (1234)'),
          controller: vSensors,
          clock: () => DateTime(2026, 12, 12, 13, 47, 20),
        ),
      ),
    );

    expect(find.byKey(const Key('diagnostic-import-history')), findsNothing);

    await pTester.tap(find.byKey(const Key('diagnostic-probe-history')));
    await pTester.pump();
    vLink.historyLines
      ..add('fenêtre 28800 minutes')
      ..add('notification cc cc 01 81 51 01 00 c9 00 2c c8 00 2c c7 00 2b c8 00 2b c8')
      ..add('notification be 00 28 be 00 28 bd 00 29 bd 00 29 bc 00 29 bc 00 2a aa 00')
      ..add('relevé terminé');
    await pTester.pump();
    await pTester.ensureVisible(find.byKey(const Key('diagnostic-import-history')));
    await pTester.tap(find.byKey(const Key('diagnostic-import-history')));
    await pTester.pumpAndSettle();

    final vSensor = vSensors.sensors.firstWhere((pSensor) => pSensor.name == 'TP357S (1234)');
    expect(vSensor.readings, isNotEmpty);
  });

  testWidgets('le relevé signale le Bluetooth occupé, puis le libère à la fin', (pTester) async {
    final vFolder = Directory.systemTemp.createTempSync('home_diag_busy');
    addTearDown(() => vFolder.deleteSync(recursive: true));
    final vFiles = BackgroundFiles(vFolder);
    final vLink = FakeTp357Link();
    await pTester.pumpWidget(
      localized(
        DiagnosticScreen(
          link: vLink,
          device: (id: 'x', name: 'TP357S (1234)'),
          files: vFiles,
        ),
      ),
    );

    await pTester.tap(find.byKey(const Key('diagnostic-probe')));
    await pTester.pump();
    vLink.probeLines.add('connexion : connected');
    await pTester.pump();
    await pTester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));

    expect(await pTester.runAsync(() => vFiles.bluetoothBusy(DateTime.now())), isTrue);

    vLink.probeLines.add('relevé terminé');
    await pTester.pump();
    await pTester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));

    expect(await pTester.runAsync(() => vFiles.bluetoothBusy(DateTime.now())), isFalse);
  });
}
