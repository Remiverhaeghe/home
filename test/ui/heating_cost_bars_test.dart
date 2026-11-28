import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/ui/heating_cost_bars.dart';

import '../support/localized.dart';

void main() {
  testWidgets('une barre par appareil, avec sa part du total', (pTester) async {
    await pTester.pumpWidget(
      localized(
        const Scaffold(
          body: HeatingCostBars(
            costs: [(name: 'Salon', cost: 10), (name: 'Poêle', cost: 30)],
          ),
        ),
      ),
    );

    expect(find.text('Qui coûte quoi sur 30 jours'), findsOneWidget);
    expect(find.text('Poêle : 30,00 € (75 %)'), findsOneWidget);
    expect(find.text('Salon : 10,00 € (25 %)'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsNWidgets(2));
  });

  testWidgets('un seul appareil : pas de comparaison', (pTester) async {
    await pTester.pumpWidget(
      localized(const Scaffold(body: HeatingCostBars(costs: [(name: 'Salon', cost: 10)]))),
    );

    expect(find.text('Qui coûte quoi sur 30 jours'), findsNothing);
  });
}
