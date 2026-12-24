import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/reading.dart';
import 'package:home/state/sensors_controller.dart';
import 'package:home/storage/sensor_store.dart';
import 'package:home/ui/overlay_screen.dart';

import '../support/localized.dart';

Sensor _sensor(String pName, double pBase) => Sensor(
  name: pName,
  readings: [
    for (var vDay = 1; vDay <= 5; vDay++)
      Reading(at: DateTime(2026, 12, vDay, 12), temp: pBase + vDay, humidity: 50),
  ],
);

void main() {
  late SensorsController vController;

  setUp(() async {
    vController = SensorsController(
      MemorySensorStore([_sensor('Salon', 18), _sensor('Cave', 8), _sensor('Chambre', 16)]),
    );
    await vController.load();
  });

  testWidgets('les trois premiers capteurs sont superposés, un touché en ajoute ou en retire', (
    pTester,
  ) async {
    await pTester.pumpWidget(localized(OverlayScreen(controller: vController)));

    expect(find.text('Température (moyenne par jour)'), findsOneWidget);
    expect(find.text('Humidité (moyenne par jour)'), findsOneWidget);

    await pTester.tap(find.byKey(const Key('overlay-Cave')));
    await pTester.pump();
    await pTester.tap(find.byKey(const Key('overlay-Chambre')));
    await pTester.pump();

    expect(find.textContaining('Choisis au moins deux capteurs'), findsOneWidget);
    expect(find.text('Température (moyenne par jour)'), findsNothing);

    await pTester.tap(find.byKey(const Key('overlay-Cave')));
    await pTester.pump();

    expect(find.text('Température (moyenne par jour)'), findsOneWidget);
  });
}
