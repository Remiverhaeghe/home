import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/reading.dart';
import 'package:home/ui/hour_grid_section.dart';

import '../support/localized.dart';

void main() {
  final vNow = DateTime(2026, 12, 12, 20);

  testWidgets('sans relevé, la carte le dit', (pTester) async {
    await pTester.pumpWidget(
      localized(
        Scaffold(
          body: HourGridSection(readings: const [], now: vNow),
        ),
      ),
    );

    expect(find.byKey(const Key('hour-grid-none')), findsOneWidget);
    expect(find.byKey(const Key('hour-grid')), findsNothing);
  });

  testWidgets('avec des relevés, la carte est dessinée avec son échelle', (pTester) async {
    final vReadings = [
      for (var vHour = 0; vHour < 24; vHour++)
        Reading(at: DateTime(2026, 12, 11, vHour), temp: 15 + vHour / 4, humidity: 50),
    ];
    await pTester.pumpWidget(
      localized(
        Scaffold(
          body: HourGridSection(readings: vReadings, now: vNow),
        ),
      ),
    );

    expect(find.byKey(const Key('hour-grid')), findsOneWidget);
    expect(find.textContaining('De 15'), findsOneWidget);
    expect(find.textContaining('aucun relevé cette heure-là'), findsOneWidget);
  });
}
