import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/climate_stats.dart';
import 'package:home/ui/axis_frame.dart';
import 'package:home/ui/day_chart.dart';
import 'package:home/ui/probe_chart.dart';
import 'package:home/ui/week_heatmap.dart';

import '../support/localized.dart';

void main() {
  test('trois graduations, de la plus basse à la plus haute', () {
    final vLabels = scaleLabels(pMin: 10, pMax: 20, pFormat: (pValue) => '$pValue');

    expect(vLabels.map((pLabel) => pLabel.text), ['20.0', '15.0', '10.0']);
    expect(vLabels.map((pLabel) => pLabel.position), [0.9, 0.5, 0.1]);
  });

  test('une courbe plate n\'a qu\'une graduation, au milieu', () {
    final vLabels = scaleLabels(pMin: 18, pMax: 18, pFormat: (pValue) => '$pValue');

    expect(vLabels.single.position, 0.5);
  });

  testWidgets('la courbe d\'une sonde porte des graduations en °C et des heures', (pTester) async {
    final vStart = DateTime(2026, 12, 1, 8);

    await pTester.pumpWidget(
      localized(
        Scaffold(
          body: ProbeChart(
            probe: [(at: vStart, temp: 18), (at: vStart.add(const Duration(hours: 4)), temp: 22)],
          ),
        ),
      ),
    );

    expect(find.text('22,0 °C'), findsOneWidget);
    expect(find.text('18,0 °C'), findsOneWidget);
    expect(find.text('08:00'), findsOneWidget);
    expect(find.text('12:00'), findsOneWidget);
  });

  testWidgets('la courbe des jours donne °C à gauche, % à droite et les dates', (pTester) async {
    final vDays = [
      for (var vIndex = 0; vIndex < 3; vIndex++)
        DayAverage(
          day: DateTime(2026, 12, 1 + vIndex),
          temp: 18.0 + vIndex,
          humidity: 40.0 + vIndex * 10,
        ),
    ];

    await pTester.pumpWidget(
      localized(
        Scaffold(
          body: DayChart(days: vDays, semanticLabel: 'courbe'),
        ),
      ),
    );

    expect(find.text('20,0 °C'), findsOneWidget);
    expect(find.text('60 %'), findsOneWidget);
    expect(find.textContaining('déc'), findsNWidgets(3));
  });

  testWidgets('la grille par heure et par jour a des heures et une légende en °C', (pTester) async {
    final vGrid = [
      for (var vDay = 0; vDay < 7; vDay++)
        [for (var vHour = 0; vHour < 24; vHour++) vHour == 7 ? 21.0 : (vHour == 3 ? 17.0 : null)],
    ];

    await pTester.pumpWidget(
      localized(
        Scaffold(
          body: WeekHeatmap(
            grid: vGrid,
            dayNames: const ['lun', 'mar', 'mer', 'jeu', 'ven', 'sam', 'dim'],
          ),
        ),
      ),
    );

    expect(find.text('12 h'), findsOneWidget);
    expect(find.byKey(const Key('week-legend')), findsOneWidget);
    expect(find.text('17,0 °C'), findsOneWidget);
    expect(find.text('21,0 °C'), findsOneWidget);
  });

  testWidgets('toucher la courbe d\'une sonde affiche l\'heure et la température du relevé', (
    pTester,
  ) async {
    final vStart = DateTime(2026, 12, 1, 8);
    await pTester.pumpWidget(
      localized(
        Scaffold(
          body: ProbeChart(
            probe: [
              (at: vStart, temp: 18),
              (at: vStart.add(const Duration(hours: 2)), temp: 20),
              (at: vStart.add(const Duration(hours: 4)), temp: 22),
            ],
          ),
        ),
      ),
    );
    expect(find.text('Touche la courbe pour lire une valeur.'), findsOneWidget);

    final vBox = pTester.getRect(find.byType(CustomPaint).last);
    await pTester.tapAt(Offset(vBox.right - 1, vBox.center.dy));
    await pTester.pump();

    expect(find.textContaining('12:00 : 22,0 °C'), findsOneWidget);
  });

  testWidgets('toucher la courbe des jours affiche la date, la température et l\'humidité', (
    pTester,
  ) async {
    final vDays = [
      for (var vIndex = 0; vIndex < 3; vIndex++)
        DayAverage(
          day: DateTime(2026, 12, 1 + vIndex),
          temp: 18.0 + vIndex,
          humidity: 40.0 + vIndex * 10,
        ),
    ];
    await pTester.pumpWidget(
      localized(
        Scaffold(
          body: DayChart(days: vDays, semanticLabel: 'courbe'),
        ),
      ),
    );

    final vBox = pTester.getRect(find.byType(CustomPaint).last);
    await pTester.tapAt(Offset(vBox.left + 1, vBox.center.dy));
    await pTester.pump();

    expect(find.textContaining('18,0 °C, 40 %'), findsOneWidget);
  });
}
