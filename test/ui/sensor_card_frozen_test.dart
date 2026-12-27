import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/reading.dart';
import 'package:home/ui/sensor_card.dart';

import '../support/localized.dart';

void main() {
  final vNow = DateTime(2026, 12, 27, 12);

  Sensor sensorAt(DateTime pAt) =>
      Sensor(name: 'a', readings: [Reading(at: pAt, temp: 20, humidity: 50)]);

  testWidgets('un capteur muet depuis deux jours est signalé figé', (pTester) async {
    await pTester.pumpWidget(
      localized(
        SensorCard(sensor: sensorAt(vNow.subtract(const Duration(days: 2))), now: vNow),
      ),
    );

    expect(find.byKey(const Key('sensor-frozen')), findsOneWidget);
    expect(find.text('Figé'), findsOneWidget);
  });

  testWidgets('un capteur à jour n\'est pas signalé', (pTester) async {
    await pTester.pumpWidget(
      localized(
        SensorCard(sensor: sensorAt(vNow.subtract(const Duration(minutes: 20))), now: vNow),
      ),
    );

    expect(find.byKey(const Key('sensor-frozen')), findsNothing);
  });

  testWidgets('sans heure de référence, rien n\'est signalé', (pTester) async {
    await pTester.pumpWidget(
      localized(SensorCard(sensor: sensorAt(DateTime(2026, 12, 1)))),
    );

    expect(find.byKey(const Key('sensor-frozen')), findsNothing);
  });
}
