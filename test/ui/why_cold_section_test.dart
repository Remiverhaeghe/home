import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/reading.dart';
import 'package:home/ui/why_cold_section.dart';

import '../support/localized.dart';

final _now = DateTime(2026, 12, 7, 12);

Sensor _room(String pName, double pTemp) => Sensor(
  name: pName,
  readings: [
    for (var vMinutes = 120; vMinutes >= 0; vMinutes -= 10)
      Reading(
        at: _now.subtract(Duration(minutes: vMinutes)),
        temp: pTemp,
        humidity: 50,
      ),
  ],
);

Future<void> _show(WidgetTester pTester, Sensor pSensor, List<Reading> pOutdoor) =>
    pTester.pumpWidget(
      localized(
        Scaffold(
          body: WhyColdSection(sensor: pSensor, others: const [], outdoor: pOutdoor, now: _now),
        ),
      ),
    );

void main() {
  testWidgets('une pièce chaude n\'affiche rien', (pTester) async {
    await _show(pTester, _room('A', 21), const []);

    expect(find.text('Pourquoi il fait froid ici ?'), findsNothing);
  });

  testWidgets('une pièce froide proche du dehors dit pourquoi', (pTester) async {
    final vOutdoor = [Reading(at: _now, temp: 12, humidity: 80)];
    await _show(pTester, _room('A', 17), vOutdoor);

    expect(find.text('Pourquoi il fait froid ici ?'), findsOneWidget);
    expect(find.textContaining('dehors'), findsOneWidget);
  });

  testWidgets('une pièce froide sans cause nette le dit', (pTester) async {
    await _show(pTester, _room('A', 17), const []);

    expect(find.textContaining('Aucune cause nette'), findsOneWidget);
  });
}
