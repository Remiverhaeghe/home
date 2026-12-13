import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/storage/detail_log.dart';
import 'package:home/storage/error_log_store.dart';
import 'package:home/storage/settings_journal.dart';
import 'package:home/ui/about_screen.dart';
import 'package:home/ui/logs_screen.dart';

import '../support/localized.dart';

void main() {
  testWidgets('seuls les onglets dont la source existe apparaissent', (pTester) async {
    await pTester.pumpWidget(
      localized(LogsScreen(log: MemoryErrorLogStore(), saveFile: (_, _) async => true)),
    );
    await pTester.pumpAndSettle();

    expect(find.text('Journaux'), findsOneWidget);
    expect(find.byKey(const Key('tab-Erreurs')), findsOneWidget);
    expect(find.byKey(const Key('tab-Réglages')), findsNothing);
    expect(find.byKey(const Key('tab-Détaillé')), findsNothing);
    expect(find.byKey(const Key('tab-Commandes')), findsNothing);
    expect(find.byKey(const Key('tab-Alertes')), findsNothing);
    expect(find.text('Aucune erreur pour le moment.'), findsOneWidget);
  });

  testWidgets('erreurs, réglages et détail ont chacun leur onglet', (pTester) async {
    final vLog = MemoryErrorLogStore()..text = '2026-12-07 09:05 StateError panne';
    await pTester.pumpWidget(
      localized(
        LogsScreen(
          log: vLog,
          saveFile: (_, _) async => true,
          settingsJournal: MemorySettingsJournal(),
          detail: MemoryDetailLog(pNow: () => DateTime(2026, 11, 28, 9)),
        ),
      ),
    );
    await pTester.pumpAndSettle();

    expect(find.textContaining('StateError'), findsNothing);
    await pTester.tap(find.byKey(const Key('error-log-body')));
    await pTester.pumpAndSettle();
    expect(find.textContaining('StateError'), findsOneWidget);

    await pTester.tap(find.byKey(const Key('tab-Réglages')));
    await pTester.pumpAndSettle();
    expect(find.text('Journal des réglages'), findsOneWidget);

    await pTester.tap(find.byKey(const Key('tab-Détaillé')));
    await pTester.pumpAndSettle();
    expect(find.text('Journal détaillé'), findsOneWidget);
  });

  testWidgets('À propos n\'a plus que l\'entrée vers les journaux quand on la lui donne', (
    pTester,
  ) async {
    final vLog = MemoryErrorLogStore()..text = 'erreur';
    await pTester.pumpWidget(
      localized(
        AboutScreen(
          log: vLog,
          saveFile: (_, _) async => true,
          logs: (_) => LogsScreen(log: vLog, saveFile: (_, _) async => true),
        ),
      ),
    );
    await pTester.pumpAndSettle();

    expect(find.text('Journal des erreurs'), findsNothing);
    await pTester.tap(find.byKey(const Key('about-logs')));
    await pTester.pumpAndSettle();

    expect(find.text('Journal des erreurs'), findsOneWidget);
  });
}
