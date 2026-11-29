import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/ui/backup_health_section.dart';

import '../support/localized.dart';

void main() {
  final vNow = DateTime(2026, 11, 29, 20);

  Future<void> show(WidgetTester pTester, DateTime? pLast, List<String> pBad) =>
      pTester.pumpWidget(
        localized(
          SingleChildScrollView(
            child: BackupHealthSection(last: pLast, now: vNow, unreadable: pBad),
          ),
        ),
      );

  testWidgets('sans sauvegarde, l\'appli le dit', (pTester) async {
    await show(pTester, null, const []);
    expect(find.byKey(const Key('backup-health-never')), findsOneWidget);
    expect(find.byKey(const Key('backup-health-ok')), findsOneWidget);
  });

  testWidgets('une sauvegarde récente ne déclenche aucun avertissement', (pTester) async {
    await show(pTester, DateTime(2026, 11, 20), const []);
    expect(find.byKey(const Key('backup-health-last')), findsOneWidget);
    expect(find.byKey(const Key('backup-health-stale')), findsNothing);
  });

  testWidgets('une sauvegarde ancienne et un fichier illisible sont signalés', (pTester) async {
    await show(pTester, DateTime(2026, 9, 1), const ['notes.json']);
    expect(
      find.text('La dernière sauvegarde date de 89 jours. Pense à en refaire une.'),
      findsOneWidget,
    );
    expect(find.textContaining('notes.json'), findsOneWidget);
    expect(find.byKey(const Key('backup-health-ok')), findsNothing);
  });
}
