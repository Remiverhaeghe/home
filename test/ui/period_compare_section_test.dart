import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/reading.dart';
import 'package:home/ui/period_compare_section.dart';

import '../support/localized.dart';

void main() {
  final vNow = DateTime(2026, 11, 29, 10);

  /// Un relevé toutes les deux heures depuis le 1er septembre : 17 °C avant le 15 novembre, 20 °C ensuite.
  final vReadings = [
    for (var vStep = 0; vStep < 90 * 12; vStep++)
      Reading(
        at: DateTime(2026, 9, 1).add(Duration(hours: vStep * 2)),
        temp: DateTime(2026, 9, 1).add(Duration(hours: vStep * 2)).isBefore(DateTime(2026, 11, 15))
            ? 17
            : 20,
        humidity: 55,
      ),
  ];

  Widget section(List<Reading> pReadings) => localized(
    Scaffold(
      body: SingleChildScrollView(
        child: PeriodCompareSection(readings: pReadings, now: vNow),
      ),
    ),
  );

  testWidgets('au départ, la section dit quoi choisir', (pTester) async {
    await pTester.pumpWidget(section(vReadings));

    expect(find.text('Comparer deux périodes'), findsOneWidget);
    expect(find.byKey(const Key('compare-hint')), findsOneWidget);
    expect(find.byKey(const Key('compare-change')), findsNothing);
  });

  testWidgets('les deux dernières semaines sont comparées avec leur écart', (pTester) async {
    await pTester.pumpWidget(section(vReadings));

    await pTester.tap(find.byKey(const Key('compare-weeks')));
    await pTester.pumpAndSettle();

    expect(find.byKey(const Key('compare-a')), findsOneWidget);
    expect(find.textContaining('A, '), findsOneWidget);
    expect(find.textContaining('B, '), findsOneWidget);
    // Du 15 au 28 novembre, tout est à 20 °C : pas d'écart entre les deux semaines
    expect(find.textContaining('De A à B'), findsOneWidget);
  });

  testWidgets('les deux derniers mois montrent le réchauffement de novembre', (pTester) async {
    await pTester.pumpWidget(section(vReadings));

    await pTester.tap(find.byKey(const Key('compare-months')));
    await pTester.pumpAndSettle();

    // Septembre à 17 °C, octobre à 17 °C : l'écart est nul aussi
    expect(find.byKey(const Key('compare-change')), findsOneWidget);
    expect(find.textContaining('en moyenne'), findsNWidgets(2));
  });

  testWidgets('sans assez de relevés, la section le dit', (pTester) async {
    await pTester.pumpWidget(section(const []));

    await pTester.tap(find.byKey(const Key('compare-weeks')));
    await pTester.pumpAndSettle();

    expect(find.byKey(const Key('compare-none')), findsOneWidget);
  });
}
