import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/week_energy.dart';
import 'package:home/ui/week_energy_wheel.dart';

import '../support/localized.dart';

void main() {
  testWidgets('la roue donne le total et la part de chaque appareil', (pTester) async {
    await pTester.pumpWidget(
      localized(
        const Scaffold(body: WeekEnergyWheel(energy: WeekEnergy(climKwh: 12, stoveKwh: 28))),
      ),
    );

    expect(find.text('Énergie de la semaine'), findsOneWidget);
    expect(find.text('40 kWh'), findsOneWidget);
    expect(find.text('Clims : 12 kWh'), findsOneWidget);
    expect(find.text('Poêle : 28 kWh'), findsOneWidget);
  });

  testWidgets('sans énergie connue, rien ne s\'affiche', (pTester) async {
    await pTester.pumpWidget(
      localized(const Scaffold(body: WeekEnergyWheel(energy: WeekEnergy()))),
    );

    expect(find.byKey(const Key('week-energy-total')), findsNothing);
  });
}
