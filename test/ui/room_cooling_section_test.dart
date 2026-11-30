import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/reading.dart';
import 'package:home/ui/room_cooling_section.dart';

import '../support/localized.dart';

void main() {
  final vNow = DateTime(2026, 12, 1, 22);
  final vReadings = [
    for (var vStep = 24; vStep >= 0; vStep--)
      Reading(
        at: vNow.subtract(Duration(minutes: vStep * 15)),
        temp: 19 + vStep * 0.125,
        humidity: 50,
      ),
  ];

  Widget page(List<Reading> pReadings) => localized(
    Scaffold(
      body: SingleChildScrollView(
        child: RoomCoolingSection(readings: pReadings, now: vNow),
      ),
    ),
  );

  testWidgets('le résultat dit la durée et l\'heure, et change avec la cible', (pTester) async {
    await pTester.pumpWidget(page(vReadings));

    expect(find.textContaining('Elle passerait sous 16,0 °C dans environ 6 h'), findsOneWidget);
    expect(find.textContaining('vers 04:00'), findsOneWidget);
    expect(find.textContaining('120 min par degré'), findsOneWidget);

    await pTester.tap(find.byKey(const Key('cooling-18')));
    await pTester.pumpAndSettle();
    expect(find.textContaining('sous 18,0 °C dans environ 2 h'), findsOneWidget);

    await pTester.tap(find.byKey(const Key('cooling-15')));
    await pTester.pumpAndSettle();
    expect(find.textContaining('sous 15,0 °C dans environ 8 h'), findsOneWidget);
  });

  testWidgets('une pièce déjà froide ou sans mesure le dit', (pTester) async {
    final vCold = [
      for (final vReading in vReadings)
        Reading(at: vReading.at, temp: vReading.temp - 6, humidity: 50),
    ];
    await pTester.pumpWidget(page(vCold));
    expect(find.textContaining('déjà sous 16,0 °C'), findsOneWidget);

    await pTester.pumpWidget(page([vReadings.last]));
    expect(find.byKey(const Key('cooling-none')), findsOneWidget);

    await pTester.pumpWidget(page(const []));
    expect(find.byKey(const Key('cooling-none')), findsNothing);
    expect(find.byKey(const Key('cooling-16')), findsNothing);
  });
}
