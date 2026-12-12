import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/reading.dart';
import 'package:home/ui/curve_analysis_section.dart';

import '../support/localized.dart';

final _now = DateTime(2026, 12, 10, 12);

List<Reading> _night(int pDay) => [
  for (var vStep = 0; vStep <= 12; vStep++)
    Reading(
      at: DateTime(2026, 12, pDay).add(Duration(minutes: 30 * vStep)),
      temp: 20 - 0.1 * vStep,
      humidity: 50,
    ),
];

void main() {
  Future<void> show(WidgetTester pTester, List<Sensor> pSensors) => pTester.pumpWidget(
    localized(
      Scaffold(
        body: CurveAnalysisSection(sensors: pSensors, now: _now),
      ),
    ),
  );

  testWidgets('une pièce qui se refroidit la nuit est nommée avec sa vitesse', (pTester) async {
    await show(pTester, [
      Sensor(name: 'chambre', label: 'Chambre', readings: [..._night(8), ..._night(9)]),
    ]);

    expect(find.byKey(const Key('curve-cooling-chambre')), findsOneWidget);
    expect(find.textContaining('Chambre'), findsWidgets);
    expect(find.textContaining('par heure'), findsOneWidget);
    expect(find.byKey(const Key('curve-none')), findsNothing);
  });

  testWidgets('sans assez de relevés, la section le dit', (pTester) async {
    await show(pTester, [Sensor(name: 'salon', readings: _night(10))]);

    expect(find.byKey(const Key('curve-none')), findsOneWidget);
  });

  testWidgets('avec la météo, la perte est aussi ramenée à l\'écart avec dehors', (pTester) async {
    final vOutdoor = [
      for (final vDay in [8, 9])
        for (var vHour = 0; vHour <= 6; vHour++)
          Reading(at: DateTime(2026, 12, vDay, vHour), temp: 5, humidity: 80),
    ];
    await pTester.pumpWidget(
      localized(
        Scaffold(
          body: CurveAnalysisSection(
            sensors: [
              Sensor(name: 'chambre', label: 'Chambre', readings: [..._night(8), ..._night(9)]),
            ],
            now: _now,
            outdoor: vOutdoor,
          ),
        ),
      ),
    );

    expect(find.byKey(const Key('curve-cooling-degree-chambre')), findsOneWidget);
    expect(find.textContaining('rapportée à l\'extérieur'), findsOneWidget);
  });

  testWidgets('sans météo, pas de ligne rapportée à l\'extérieur', (pTester) async {
    await show(pTester, [
      Sensor(name: 'chambre', readings: [..._night(8), ..._night(9)]),
    ]);

    expect(find.byKey(const Key('curve-cooling-degree-chambre')), findsNothing);
  });
}
