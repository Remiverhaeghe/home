import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/ui/probe_chart.dart';

import '../support/localized.dart';

void main() {
  testWidgets('la courbe d\'une sonde se décrit au lecteur d\'écran', (pTester) async {
    final vHandle = pTester.ensureSemantics();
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

    expect(
      find.bySemanticsLabel('Courbe de la sonde : 2 relevés, de 18,0 °C à 22,0 °C'),
      findsOneWidget,
    );
    vHandle.dispose();
  });
}
