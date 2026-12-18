import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/house.dart';
import 'package:home/logic/reading.dart';
import 'package:home/ui/rooms_analysis_section.dart';
import 'package:home/ui/trends_section.dart';
import 'package:home/ui/week_heatmap.dart';

import '../support/localized.dart';

void main() {
  final vNow = DateTime(2026, 12, 15, 12);

  List<Reading> hourly(DateTime pFrom, DateTime pTo, double pTemp, [double pHumidity = 50]) => [
    for (var vAt = pFrom; vAt.isBefore(pTo); vAt = vAt.add(const Duration(hours: 1)))
      Reading(at: vAt, temp: pTemp, humidity: pHumidity),
  ];

  testWidgets('les tendances d\'un capteur montrent habitude, grille et extérieur', (
    pTester,
  ) async {
    pTester.view.physicalSize = const Size(1200, 3000);
    pTester.view.devicePixelRatio = 1;
    addTearDown(pTester.view.reset);
    final vReadings = [
      for (var vDay = 0; vDay < 4; vDay++) ...[
        Reading(at: DateTime(2026, 12, 11 + vDay, 6, 40), temp: 20, humidity: 50),
        Reading(at: DateTime(2026, 12, 11 + vDay, 7), temp: 21, humidity: 72),
        Reading(at: DateTime(2026, 12, 11 + vDay, 12), temp: 21, humidity: 50),
      ],
    ];
    final vOutdoor = hourly(DateTime(2026, 12, 13), DateTime(2026, 12, 15), 6);

    await pTester.pumpWidget(
      localized(
        Scaffold(
          body: SingleChildScrollView(
            child: TrendsSection(readings: vReadings, outdoor: vOutdoor),
          ),
        ),
      ),
    );

    expect(find.byKey(const Key('trends-habit')), findsOneWidget);
    expect(find.text('7 h'), findsOneWidget);
    expect(find.textContaining('fois en 30 j'), findsOneWidget);
    expect(find.byType(WeekHeatmap), findsOneWidget);
    expect(find.text('Pièce et extérieur sur 24 h'), findsOneWidget);
    expect(find.byKey(const Key('week-4-6')), findsOneWidget);
    // 11 décembre 2026 : un vendredi, case de 7 h remplie, case de 3 h vide
    expect(find.byKey(const Key('trends-month')), findsNothing);
  });

  testWidgets('sans relevés d\'extérieur, pas de courbe de comparaison', (pTester) async {
    await pTester.pumpWidget(
      localized(
        Scaffold(
          body: SingleChildScrollView(
            child: TrendsSection(readings: hourly(DateTime(2026, 12, 14), vNow, 20)),
          ),
        ),
      ),
    );

    expect(find.text('Pièce et extérieur sur 24 h'), findsNothing);
  });

  testWidgets('la tenue en chaleur se note et se rapporte à dehors', (pTester) async {
    pTester.view.physicalSize = const Size(1200, 3000);
    pTester.view.devicePixelRatio = 1;
    addTearDown(pTester.view.reset);
    // Quatre nuits : la pièce part de 20 °C et perd 0,5 °C par heure, dehors à 0 °C
    final vReadings = [
      for (var vNight = 0; vNight < 4; vNight++) ...[
        for (var vHour = 0; vHour <= 6; vHour++)
          Reading(
            at: DateTime(2026, 12, 10 + vNight, 22 + vHour),
            temp: 20 - 0.5 * vHour,
            humidity: 50,
          ),
        Reading(at: DateTime(2026, 12, 11 + vNight, 8), temp: 20, humidity: 50),
      ],
    ];

    await pTester.pumpWidget(
      localized(
        Scaffold(
          body: SingleChildScrollView(
            child: TrendsSection(
              readings: vReadings,
              outdoor: hourly(DateTime(2026, 12, 10), DateTime(2026, 12, 15), 0),
            ),
          ),
        ),
      ),
    );

    expect(find.text('Garde la chaleur'), findsOneWidget);
    expect(find.text('3/5'), findsOneWidget);
    expect(find.byKey(const Key('trends-inertia')), findsOneWidget);
    expect(find.textContaining('avec 0,0 °C maintenant'), findsOneWidget);
  });

  testWidgets('sans météo, la perte d\'un degré se lit sans elle', (pTester) async {
    final vReadings = [
      for (var vHour = 0; vHour <= 6; vHour++)
        Reading(at: DateTime(2026, 12, 14, 22 + vHour), temp: 20 - 0.5 * vHour, humidity: 50),
    ];

    await pTester.pumpWidget(
      localized(
        Scaffold(
          body: SingleChildScrollView(child: TrendsSection(readings: vReadings)),
        ),
      ),
    );

    expect(find.text('Garde la chaleur'), findsNothing);
    expect(find.text('2 h 00'), findsOneWidget);
    expect(find.text('sans la météo'), findsOneWidget);
  });

  testWidgets('les pièces sont classées, la buée signalée, les degrés-jours donnés', (
    pTester,
  ) async {
    final vHouse = const House()
        .withPlace('A', const SensorPlace(room: 'Salon'))
        .withPlace('B', const SensorPlace(room: 'Cave'));
    final vFrom = vNow.subtract(const Duration(days: 2));

    await pTester.pumpWidget(
      localized(
        Scaffold(
          body: SingleChildScrollView(
            child: RoomsAnalysisSection(
              sensors: [
                Sensor(name: 'A', readings: hourly(vFrom, vNow, 20, 50)),
                Sensor(name: 'B', readings: hourly(vFrom, vNow, 20, 90)),
              ],
              house: vHouse,
              now: vNow,
              outdoor: hourly(DateTime(2026, 12, 12), DateTime(2026, 12, 15), 8),
            ),
          ),
        ),
      ),
    );

    await pTester.tap(find.byKey(const Key('rooms-analysis')));
    await pTester.pumpAndSettle();

    expect(find.byKey(const Key('ranking-Salon')), findsOneWidget);
    expect(
      find.descendant(of: find.byKey(const Key('ranking-Salon')), matching: find.text('100 %')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('ranking-hint')), findsOneWidget);
    expect(find.byKey(const Key('dew-Cave')), findsOneWidget);
    expect(find.textContaining('Buée possible'), findsOneWidget);
    expect(find.byKey(const Key('degree-days')), findsOneWidget);
    expect(find.textContaining('30 degrés-jours sur 3 jours'), findsOneWidget);
    expect(find.text('10 °C par jour'), findsOneWidget);
  });

  testWidgets('sans relevé, la section des pièces reste vide', (pTester) async {
    await pTester.pumpWidget(
      localized(
        Scaffold(
          body: RoomsAnalysisSection(sensors: const [], house: const House(), now: vNow),
        ),
      ),
    );

    expect(find.text('Confort sur 7 jours'), findsNothing);
  });

  testWidgets('l\'air humide et la tendance de confort s\'affichent par pièce', (pTester) async {
    pTester.view.physicalSize = const Size(1200, 3000);
    pTester.view.devicePixelRatio = 1;
    addTearDown(pTester.view.reset);
    final vHouse = const House().withPlace('A', const SensorPlace(room: 'Bain'));
    final vSensor = Sensor(
      name: 'A',
      readings: [
        ...hourly(
          vNow.subtract(const Duration(days: 14)),
          vNow.subtract(const Duration(days: 7)),
          21,
          50,
        ),
        ...hourly(vNow.subtract(const Duration(days: 7)), vNow, 21, 75),
      ],
    );

    await pTester.pumpWidget(
      localized(
        Scaffold(
          body: SingleChildScrollView(
            child: RoomsAnalysisSection(sensors: [vSensor], house: vHouse, now: vNow),
          ),
        ),
      ),
    );

    expect(find.text('Un risque de buée ou de moisissure est à surveiller.'), findsOneWidget);
    await pTester.tap(find.byKey(const Key('rooms-analysis')));
    await pTester.pumpAndSettle();

    expect(find.byKey(const Key('mold-Bain')), findsOneWidget);
    expect(find.textContaining('à 70 % d\'humidité'), findsOneWidget);
    expect(find.byKey(const Key('trend-Bain')), findsOneWidget);
    expect(find.textContaining('-100 pts'), findsOneWidget);
  });
}
