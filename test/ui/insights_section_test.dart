import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/house.dart';
import 'package:home/logic/reading.dart';
import 'package:home/ui/insights_section.dart';
import 'package:home/ui/rooms_leak_section.dart';

import '../support/localized.dart';

List<Reading> falling(DateTime pStart, double pStep) => [
  for (var vIndex = 0; vIndex <= 6; vIndex++)
    Reading(
      at: pStart.add(Duration(minutes: vIndex * 10)),
      temp: 20 - vIndex * pStep,
      humidity: 55,
    ),
];

void main() {
  testWidgets('les tendances du capteur s\'affichent', (pTester) async {
    final vStart = DateTime(2026, 12, 7, 23);
    await pTester.pumpWidget(
      localized(Scaffold(body: InsightsSection(readings: falling(vStart, 0.25)))),
    );

    expect(find.text('Tendances'), findsOneWidget);
    expect(find.text('Semaine'), findsOneWidget);
    expect(
      pTester.widget<Text>(find.byKey(const Key('insights-period-7'))).data,
      startsWith('19'),
    );
    expect(find.text('pas encore mesuré'), findsOneWidget);
    expect(find.text('Refroidissement'), findsNothing);
    expect(pTester.widget<Text>(find.byKey(const Key('insights-coldest'))).data, '0 h');
  });

  testWidgets('moins de deux relevés : rien', (pTester) async {
    await pTester.pumpWidget(
      localized(
        Scaffold(
          body: InsightsSection(
            readings: [Reading(at: DateTime(2026, 12, 7), temp: 20, humidity: 50)],
          ),
        ),
      ),
    );

    expect(find.text('Tendances'), findsNothing);
  });

  testWidgets('le classement nomme la pièce qui perd le plus vite', (pTester) async {
    final vStart = DateTime(2026, 12, 7, 23);
    await pTester.pumpWidget(
      localized(
        Scaffold(
          body: RoomsLeakSection(
            sensors: [
              Sensor(name: 's1', readings: falling(vStart, 0.1)),
              Sensor(name: 's2', readings: falling(vStart, 0.4)),
            ],
            house: const House(
              places: {
                's1': SensorPlace(room: 'Salon', floor: 0),
                's2': SensorPlace(room: 'Chambre', floor: 1),
              },
            ),
          ),
        ),
      ),
    );

    expect(find.text('Pièces qui perdent la chaleur le plus vite'), findsOneWidget);
    expect(find.textContaining('Chambre :'), findsOneWidget);
    expect(find.textContaining('Salon :'), findsOneWidget);
  });
}
