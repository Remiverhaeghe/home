import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/read_health.dart';
import 'package:home/logic/reading.dart';
import 'package:home/logic/detail_log.dart';
import 'package:home/storage/background_files.dart';
import 'package:home/storage/detail_log.dart';
import 'package:home/storage/response_log.dart';
import 'package:home/ui/reading_health_screen.dart';

import '../support/fake_background.dart';
import '../support/localized.dart';

void main() {
  final vNow = DateTime(2026, 12, 7, 14);
  late Directory vFolder;
  late BackgroundFiles vFiles;
  late FakeBackgroundControl vControl;

  setUp(() {
    vFolder = Directory.systemTemp.createTempSync('home_health_screen');
    vFiles = BackgroundFiles(vFolder);
    vControl = FakeBackgroundControl();
  });
  tearDown(() => vFolder.deleteSync(recursive: true));

  /// L'écran est long : sur un petit écran, la liste n'aurait pas construit ses dernières lignes.
  void tallScreen(WidgetTester pTester) {
    pTester.view.physicalSize = const Size(1200, 4000);
    pTester.view.devicePixelRatio = 1;
    addTearDown(pTester.view.reset);
  }

  Future<void> open(WidgetTester pTester, {ReadHealth? pHealth}) async {
    tallScreen(pTester);
    if (pHealth != null) {
      await pTester.runAsync(() => vFiles.saveHealth(pHealth));
    }
    await pTester.pumpWidget(
      localized(ReadingHealthScreen(files: vFiles, background: vControl, clock: () => vNow)),
    );
    for (var vTry = 0; vTry < 20; vTry++) {
      await pTester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await pTester.pump();
    }
  }

  testWidgets('sans tour de relevé, l\'écran invite à activer le suivi', (pTester) async {
    await open(pTester);

    expect(find.textContaining('Aucun tour de relevé'), findsOneWidget);
  });

  testWidgets('chaque capteur montre son dernier relevé, sa série et sa réussite', (pTester) async {
    final vHealth = const ReadHealth()
        .record('Salon', vNow.subtract(const Duration(minutes: 20)), pOk: true)
        .record('Salon', vNow.subtract(const Duration(minutes: 10)), pOk: false)
        .record('Salon', vNow, pOk: false);
    await open(pTester, pHealth: vHealth);

    expect(find.text('Salon'), findsOneWidget);
    expect(find.textContaining('2 tours manqués d\'affilée'), findsOneWidget);
    expect(find.textContaining('Réussite sur 7 jours : 33 %'), findsOneWidget);
    expect(find.textContaining('Aujourd\'hui : 1 réussis, 2 manqués'), findsOneWidget);
    expect(find.textContaining('Dernier relevé réussi'), findsOneWidget);
  });

  testWidgets('une carte répond à « tout marche ? » avant le détail de chaque capteur', (
    pTester,
  ) async {
    final vHealth = const ReadHealth()
        .record('Salon', vNow.subtract(const Duration(minutes: 20)), pOk: true)
        .record('Cave', vNow.subtract(const Duration(hours: 3)), pOk: true);
    await open(pTester, pHealth: vHealth);

    expect(find.byKey(const Key('health-summary')), findsOneWidget);
    expect(
      find.text('Capteurs : 1 sur 2 ont répondu depuis moins d\'une heure'),
      findsOneWidget,
    );
    expect(find.textContaining('Lectures réussies aujourd\'hui : 100 %'), findsOneWidget);
    // Envoi de nuit non activé : aucune ligne à son sujet
    expect(find.textContaining('Envoi de nuit'), findsNothing);
  });

  testWidgets('un capteur qui n\'a jamais répondu le dit', (pTester) async {
    await open(pTester, pHealth: const ReadHealth().record('Chambre', vNow, pOk: false));

    expect(find.textContaining('Aucun relevé réussi en arrière-plan'), findsOneWidget);
    expect(find.textContaining('1 tour manqué d\'affilée'), findsOneWidget);
  });

  testWidgets('l\'économie de batterie se signale et se demande', (pTester) async {
    await open(pTester);

    expect(find.textContaining('Android peut couper le relevé'), findsOneWidget);

    await pTester.tap(find.byKey(const Key('battery-allow')));
    for (var vTry = 0; vTry < 10; vTry++) {
      await pTester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await pTester.pump();
    }

    expect(vControl.batteryRequests, 1);
    expect(find.textContaining('Home n\'est pas limitée'), findsOneWidget);
    expect(find.byKey(const Key('battery-allow')), findsNothing);
  });

  testWidgets('la fréquence choisie est rangée dans le fichier du service', (pTester) async {
    await open(pTester);
    expect(await pTester.runAsync(vFiles.readIntervalMinutes), 5);

    final vDropdown = pTester.widget<DropdownButton<int>>(find.byKey(const Key('read-interval')));
    expect(vDropdown.value, 5);
    await pTester.runAsync(() async => vDropdown.onChanged!(15));
    await pTester.pump();

    var vSaved = 5;
    for (var vTry = 0; vTry < 20 && vSaved != 15; vTry++) {
      await pTester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      vSaved = await pTester.runAsync(vFiles.readIntervalMinutes) ?? 5;
    }

    expect(vSaved, 15);
  });

  testWidgets('sans requête notée, l\'écran explique ce qui apparaîtra', (pTester) async {
    await open(pTester);

    expect(find.textContaining('Aucune requête notée'), findsOneWidget);
  });

  testWidgets('les temps de réponse des appareils montrent le plus fragile en premier', (
    pTester,
  ) async {
    final vLog = FileResponseLog(vFolder, pNow: () => vNow.subtract(const Duration(minutes: 5)));
    await pTester.runAsync(() async {
      for (var vIndex = 0; vIndex < 4; vIndex++) {
        await vLog.record('192.168.x.20', 150);
      }
      await vLog.record('192.168.x.21', null);
      await vLog.record('192.168.x.21', 100);
    });

    await open(pTester);

    expect(find.textContaining('192.168.x.21 · fragile'), findsOneWidget);
    expect(find.textContaining('192.168.x.20 · rapide'), findsOneWidget);
    expect(find.textContaining('1 échec(s) sur 2'), findsOneWidget);
    expect(find.textContaining('médiane 150 ms'), findsOneWidget);
    expect(
      pTester.getTopLeft(find.byKey(const Key('response-192.168.x.21'))).dy,
      lessThan(pTester.getTopLeft(find.byKey(const Key('response-192.168.x.20'))).dy),
    );
  });

  testWidgets('la carte des trous donne le plus long trou et sa cause d\'après le journal', (
    pTester,
  ) async {
    final vSalon = Sensor(
      name: 'TP357S-B5D0',
      label: 'Salon',
      readings: [
        for (var vMinutes = 0; vMinutes <= 60; vMinutes += 5)
          Reading(
            at: DateTime(2026, 12, 7, 6).add(Duration(minutes: vMinutes)),
            temp: 20,
            humidity: 50,
          ),
        for (var vMinutes = 0; vMinutes <= 180; vMinutes += 5)
          Reading(
            at: DateTime(2026, 12, 7, 10).add(Duration(minutes: vMinutes)),
            temp: 20,
            humidity: 50,
          ),
      ],
    );
    final vJournal = MemoryDetailLog(on: true)
      ..text = detailEntry(DateTime(2026, 12, 7, 7, 5), 'service', 'processus de relevé arrêté');

    tallScreen(pTester);
    await pTester.pumpWidget(
      localized(
        ReadingHealthScreen(
          files: vFiles,
          background: vControl,
          sensors: [vSalon],
          detail: vJournal,
          clock: () => vNow,
        ),
      ),
    );
    for (var vTry = 0; vTry < 20; vTry++) {
      await pTester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await pTester.pump();
    }

    expect(find.text('Salon'), findsOneWidget);
    expect(find.byKey(const Key('gaps-TP357S-B5D0')), findsOneWidget);
    expect(find.textContaining('1 trou(s), le plus long : 3 h 0 min'), findsOneWidget);
    expect(
      find.text('Cause probable d\'après le journal : processus de relevé arrêté'),
      findsOneWidget,
    );
  });

  testWidgets('sans capteur, la carte des trous le dit', (pTester) async {
    await open(pTester);

    expect(find.text('Aucun capteur n\'a encore de relevé.'), findsOneWidget);
  });
}
