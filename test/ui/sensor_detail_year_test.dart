import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/reading.dart';
import 'package:home/ui/last_year_section.dart';
import 'package:home/ui/typical_day_section.dart';

import '../support/localized.dart';

void main() {
  final vNow = DateTime(2026, 11, 29, 12);

  List<Reading> hourly(DateTime pEnd, int pHours, double pTemp) => [
    for (var vHour = 0; vHour < pHours; vHour++)
      Reading(
        at: pEnd.subtract(Duration(hours: vHour)),
        temp: pTemp,
        humidity: 55,
      ),
  ];

  Future<void> show(WidgetTester pTester, Widget pChild) async {
    pTester.view.physicalSize = const Size(1200, 2000);
    pTester.view.devicePixelRatio = 1;
    addTearDown(pTester.view.reset);
    await pTester.pumpWidget(localized(Scaffold(body: SingleChildScrollView(child: pChild))));
  }

  testWidgets('la comparaison avec l\'an dernier donne les deux moyennes et l\'écart', (
    pTester,
  ) async {
    final vReadings = [
      ...hourly(DateTime(2025, 11, 29, 12), 200, 18.5),
      ...hourly(vNow, 200, 19.5),
    ];

    await show(pTester, LastYearSection(readings: vReadings, now: vNow));

    final vText = pTester.widget<Text>(find.byKey(const Key('last-year-line'))).data!;
    expect(vText, contains('Sur 30 jours'));
    expect(vText, contains('+1,0'));
    expect(find.byKey(const Key('last-year-none')), findsNothing);
  });

  testWidgets('sans relevés de l\'an dernier, la section le dit', (pTester) async {
    await show(pTester, LastYearSection(readings: hourly(vNow, 200, 19), now: vNow));

    expect(find.byKey(const Key('last-year-none')), findsOneWidget);
  });

  testWidgets('la journée type montre la légende et la courbe', (pTester) async {
    final vReadings = [
      for (var vDay = 23; vDay <= 28; vDay++)
        for (var vHour = 0; vHour < 24; vHour++)
          for (final vMinute in [5, 35])
            Reading(at: DateTime(2026, 11, vDay, vHour, vMinute), temp: 19, humidity: 50),
    ];

    await show(pTester, TypicalDaySection(readings: vReadings, now: vNow));

    expect(find.byKey(const Key('typical-chart')), findsOneWidget);
    expect(find.byKey(const Key('typical-legend')), findsOneWidget);
    expect(find.text('Semaine · 5 j'), findsOneWidget);
    expect(find.text('Week-end · 1 j'), findsOneWidget);
  });

  testWidgets('sans assez de relevés, pas de courbe', (pTester) async {
    await show(pTester, TypicalDaySection(readings: const [], now: vNow));

    expect(find.byKey(const Key('typical-none')), findsOneWidget);
    expect(find.byKey(const Key('typical-chart')), findsNothing);
  });
}
