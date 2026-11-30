import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/reading.dart';
import 'package:home/ui/season_compare_section.dart';

import '../support/localized.dart';

List<Reading> _days(DateTime pFrom, DateTime pTo, double pTemp) => [
  for (var vDay = pFrom; vDay.isBefore(pTo); vDay = DateTime(vDay.year, vDay.month, vDay.day + 1))
    for (var vHour = 0; vHour < 24; vHour += 2)
      Reading(at: DateTime(vDay.year, vDay.month, vDay.day, vHour), temp: pTemp, humidity: 50),
];

void main() {
  final vNow = DateTime(2026, 11, 29, 12);

  testWidgets('la comparaison dit si la saison est plus douce ou plus fraîche', (pTester) async {
    await pTester.pumpWidget(
      localized(
        SingleChildScrollView(
          child: SeasonCompareSection(
            readings: [
              ..._days(DateTime(2025, 10), DateTime(2025, 11, 29), 17),
              ..._days(DateTime(2026, 10), DateTime(2026, 11, 29), 19),
            ],
            now: vNow,
          ),
        ),
      ),
    );

    expect(find.byKey(const Key('season-compare-line')), findsOneWidget);
    expect(find.textContaining('plus douce de 2,0'), findsOneWidget);
    expect(find.textContaining('59 jours'), findsWidgets);
  });

  testWidgets('une saison plus fraîche ou presque identique se dit autrement', (pTester) async {
    await pTester.pumpWidget(
      localized(
        SingleChildScrollView(
          child: SeasonCompareSection(
            readings: [
              ..._days(DateTime(2025, 10), DateTime(2025, 11, 29), 19),
              ..._days(DateTime(2026, 10), DateTime(2026, 11, 29), 17),
            ],
            now: vNow,
          ),
        ),
      ),
    );
    expect(find.textContaining('plus fraîche de 2,0'), findsOneWidget);

    await pTester.pumpWidget(
      localized(
        SingleChildScrollView(
          child: SeasonCompareSection(
            readings: [
              ..._days(DateTime(2025, 10), DateTime(2025, 11, 29), 19),
              ..._days(DateTime(2026, 10), DateTime(2026, 11, 29), 19.2),
            ],
            now: vNow,
          ),
        ),
      ),
    );
    expect(find.textContaining('demi-degré'), findsOneWidget);
  });

  testWidgets('sans saison précédente, rien ne s\'affiche', (pTester) async {
    await pTester.pumpWidget(
      localized(
        SingleChildScrollView(
          child: SeasonCompareSection(
            readings: _days(DateTime(2026, 10), DateTime(2026, 11, 29), 19),
            now: vNow,
          ),
        ),
      ),
    );

    expect(find.byKey(const Key('season-compare-line')), findsNothing);
  });
}
