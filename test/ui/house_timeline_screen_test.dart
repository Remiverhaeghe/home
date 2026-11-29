import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/alert_history.dart';
import 'package:home/logic/alerts.dart';
import 'package:home/logic/detail_log.dart';
import 'package:home/logic/notes.dart';
import 'package:home/state/drying_controller.dart';
import 'package:home/state/notes_controller.dart';
import 'package:home/storage/drying_store.dart';
import 'package:home/storage/notes_store.dart';
import 'package:home/storage/background_files.dart';
import 'package:home/storage/detail_log.dart';
import 'package:home/ui/house_timeline_screen.dart';

import '../support/localized.dart';

void main() {
  late Directory vFolder;
  late BackgroundFiles vFiles;
  late MemoryDetailLog vJournal;

  setUp(() {
    vFolder = Directory.systemTemp.createTempSync('home_timeline');
    vFiles = BackgroundFiles(vFolder);
    vJournal = MemoryDetailLog(on: true)
      ..text = [
        detailEntry(DateTime(2026, 11, 29, 8, 10), 'evenement', 'clim 192.168.x.20 : marche'),
        detailEntry(DateTime(2026, 11, 29, 8, 12), 'clim', '192.168.x.20 : réponse en 300 ms'),
        detailEntry(DateTime(2026, 11, 29, 10), 'poele', '192.168.x.60 : étape 7, avant : 0'),
        detailEntry(DateTime(2026, 11, 28, 22), 'evenement', 'relais « Garage » : impulsion'),
      ].join('\n');
  });
  tearDown(() => vFolder.deleteSync(recursive: true));

  Future<void> open(WidgetTester pTester, {Map<String, String> pNames = const {}}) async {
    await pTester.runAsync(
      () => vFiles.saveAlertHistory([
        AlertEntry(at: DateTime(2026, 11, 29, 9), sensorName: 'Salon', kind: AlertKind.frost),
      ]),
    );
    await pTester.pumpWidget(
      localized(HouseTimelineScreen(files: vFiles, detail: vJournal, names: pNames)),
    );
    for (var vTry = 0; vTry < 20; vTry++) {
      await pTester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await pTester.pump();
    }
  }

  testWidgets('alertes, commandes et étapes se suivent, sans les simples requêtes', (
    pTester,
  ) async {
    await open(pTester);

    expect(find.text('Salon : risque de gel'), findsOneWidget);
    expect(find.text('clim 192.168.x.20 : marche'), findsOneWidget);
    expect(find.text('192.168.x.60 : étape 7, avant : 0'), findsOneWidget);
    expect(find.text('relais « Garage » : impulsion'), findsOneWidget);
    expect(find.textContaining('réponse en 300 ms'), findsNothing);
  });

  testWidgets('le plus récent est en haut, groupé par jour', (pTester) async {
    await open(pTester);

    final vStage = pTester.getTopLeft(find.text('192.168.x.60 : étape 7, avant : 0')).dy;
    final vAlert = pTester.getTopLeft(find.text('Salon : risque de gel')).dy;
    final vCommand = pTester.getTopLeft(find.text('clim 192.168.x.20 : marche')).dy;
    final vOld = pTester.getTopLeft(find.text('relais « Garage » : impulsion')).dy;
    expect(vStage, lessThan(vAlert));
    expect(vAlert, lessThan(vCommand));
    expect(vCommand, lessThan(vOld));
    expect(find.text('10:00'), findsOneWidget);
    expect(find.text('22:00'), findsOneWidget);
  });

  testWidgets('les adresses masquées prennent le nom de l\'appareil à l\'écran', (pTester) async {
    await open(pTester, pNames: {'192.168.x.20': 'Clim salon', '192.168.x.60': 'Poêle'});

    expect(find.text('clim Clim salon : marche'), findsOneWidget);
    expect(find.text('Poêle : étape 7, avant : 0'), findsOneWidget);
    expect(vJournal.text, contains('192.168.x.20'));
  });

  testWidgets('une puce ne garde que les commandes, puis revient à tout', (pTester) async {
    await open(pTester);

    await pTester.tap(find.byKey(const Key('timeline-kind-command')));
    await pTester.pumpAndSettle();
    expect(find.text('clim 192.168.x.20 : marche'), findsOneWidget);
    expect(find.text('Salon : risque de gel'), findsNothing);

    await pTester.tap(find.byKey(const Key('timeline-kind-command')));
    await pTester.pumpAndSettle();
    expect(find.text('Salon : risque de gel'), findsOneWidget);
  });

  testWidgets('une sorte sans événement le dit', (pTester) async {
    await open(pTester);

    await pTester.tap(find.byKey(const Key('timeline-kind-mode')));
    await pTester.pumpAndSettle();

    expect(find.text('Aucun événement de cette sorte.'), findsOneWidget);
  });

  testWidgets('sans alerte ni événement, l\'écran explique ce qui apparaîtra', (pTester) async {
    vJournal.text = '';
    await pTester.pumpWidget(localized(HouseTimelineScreen(files: vFiles, detail: vJournal)));
    for (var vTry = 0; vTry < 10; vTry++) {
      await pTester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await pTester.pump();
    }

    expect(find.textContaining('Rien à montrer'), findsOneWidget);
  });

  testWidgets('les notes de pièce et le séchage apparaissent sous le filtre Chantier', (
    pTester,
  ) async {
    final vNotes = NotesController(
      MemoryNotesStore([
        HouseNote(at: DateTime(2026, 11, 28), text: 'Chape coulée', room: 'Salon'),
      ]),
    );
    await vNotes.load();
    final vDrying = DryingController(MemoryDryingStore({'Salon': DateTime(2026, 11, 29, 7)}));
    await vDrying.load();
    await pTester.runAsync(() => vFiles.saveAlertHistory([]));
    await pTester.pumpWidget(
      localized(
        HouseTimelineScreen(files: vFiles, detail: vJournal, notes: vNotes, drying: vDrying),
      ),
    );
    for (var vTry = 0; vTry < 20; vTry++) {
      await pTester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await pTester.pump();
    }

    expect(find.text('Salon : Chape coulée'), findsOneWidget);
    expect(find.text('Salon : Suivi du séchage commencé'), findsOneWidget);

    await pTester.tap(find.byKey(const Key('timeline-kind-site')));
    await pTester.pump();

    expect(find.text('Salon : Chape coulée'), findsOneWidget);
    expect(find.textContaining('étape 7'), findsNothing);
  });
}
