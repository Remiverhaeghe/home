import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/reading.dart';
import 'package:home/ui/open_windows_section.dart';

import '../support/localized.dart';

final _now = DateTime(2026, 11, 29, 12);

Reading _r(int pMinutes, double pTemp) =>
    Reading(at: DateTime(2026, 11, 29, 9).add(Duration(minutes: pMinutes)), temp: pTemp, humidity: 50);

void main() {
  Future<void> show(WidgetTester pTester, List<Sensor> pSensors) => pTester.pumpWidget(
    localized(
      Scaffold(body: OpenWindowsSection(sensors: pSensors, now: _now)),
    ),
  );

  testWidgets('une chute durable est nommée avec la pièce', (pTester) async {
    await show(pTester, [
      Sensor(name: 'chambre', label: 'Chambre', readings: [_r(0, 20), _r(10, 18), _r(50, 17.5)]),
    ]);

    expect(find.textContaining('Chambre'), findsWidgets);
    expect(find.textContaining('toujours au frais'), findsOneWidget);
    expect(find.byKey(const Key('open-none')), findsNothing);
  });

  testWidgets('une température revenue à la normale le dit', (pTester) async {
    await show(pTester, [
      Sensor(
        name: 'salon',
        readings: [_r(0, 20), _r(10, 18), _r(40, 18), _r(60, 20)],
      ),
    ]);

    expect(find.textContaining('revenu à la normale'), findsOneWidget);
  });

  testWidgets('rien à signaler : la section le dit', (pTester) async {
    await show(pTester, [
      Sensor(name: 'salon', readings: [_r(0, 20), _r(30, 20)]),
    ]);

    expect(find.byKey(const Key('open-none')), findsOneWidget);
  });
}
