import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/history_schedule.dart';
import 'package:home/storage/background_files.dart';
import 'package:home/ui/history_tries_section.dart';

import '../support/localized.dart';

void main() {
  final vNow = DateTime(2026, 12, 13, 19, 30);

  Future<BackgroundFiles> files(WidgetTester pTester, {required bool pOn}) async {
    final vFolder = Directory.systemTemp.createTempSync('home_tries_ui');
    addTearDown(() => vFolder.deleteSync(recursive: true));
    final vFiles = BackgroundFiles(vFolder);
    await pTester.runAsync(() async {
      if (pOn) {
        await vFiles.setHistoryEnabled(pOn: true);
        await vFiles.noteHistoryTry(vNow, 2);
        await vFiles.noteHistorySensorDone(vNow, 'TP357S (0001)');
      }
    });

    return vFiles;
  }

  Future<void> open(WidgetTester pTester, BackgroundFiles pFiles) async {
    await pTester.pumpWidget(
      localized(
        Scaffold(
          body: HistoryTriesSection(files: pFiles, clock: () => vNow),
        ),
      ),
    );
    for (var vTry = 0; vTry < 40; vTry++) {
      await pTester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await pTester.pump();
    }
  }

  testWidgets('activée : essais du jour, capteurs relus et pas encore de réussite', (
    pTester,
  ) async {
    await open(pTester, await files(pTester, pOn: true));

    expect(find.byKey(const Key('history-tries-section')), findsOneWidget);
    expect(find.text('Pas encore réussie.'), findsOneWidget);
    expect(find.text('Aujourd\'hui : 2 essai(s) sur 3'), findsOneWidget);
    expect(find.textContaining('TP357S (0001)'), findsOneWidget);
  });

  testWidgets('désactivée : rien n\'est affiché', (pTester) async {
    await open(pTester, await files(pTester, pOn: false));

    expect(find.byKey(const Key('history-tries-section')), findsNothing);
  });

  testWidgets('un rattrapage se lit même sans récupération du soir', (pTester) async {
    final vFiles = await files(pTester, pOn: false);
    await pTester.runAsync(
      () => vFiles.saveCatchUp(
        CatchUpResult(
          at: DateTime(2026, 12, 13, 18, 45),
          outage: '10 h 20',
          count: 124,
          missing: const ['TP357S (BF78)'],
        ),
      ),
    );
    await open(pTester, vFiles);

    expect(find.byKey(const Key('history-catch-up')), findsOneWidget);
    expect(
      find.textContaining('après 10 h 20 d\'absence, 124 relevé(s) ajouté(s)'),
      findsOneWidget,
    );
    expect(find.text('Sans réponse au rattrapage : TP357S (BF78)'), findsOneWidget);
    expect(find.textContaining('essai(s) sur'), findsNothing);
  });
}
