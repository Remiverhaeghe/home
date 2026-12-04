import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/day_advice.dart';
import 'package:home/ui/dashboard_advice_block.dart';

import '../support/localized.dart';

void main() {
  testWidgets('chaque conseil dit pour quel jour, avec la température dans l\'unité choisie', (
    pTester,
  ) async {
    await pTester.pumpWidget(
      localized(
        const Scaffold(
          body: DashboardAdviceBlock(
            advice: [
              DayAdvice(kind: AdviceKind.frost, today: true, value: -2),
              DayAdvice(kind: AdviceKind.hot, today: false, value: 31),
              DayAdvice(kind: AdviceKind.preheat, today: false, minutes: 40),
            ],
          ),
        ),
      ),
    );

    expect(find.byKey(const Key('dash-advice')), findsOneWidget);
    expect(find.text('Aujourd\'hui : gel annoncé, -2,0 °C au plus bas'), findsOneWidget);
    expect(find.text('Demain : journée chaude annoncée, 31,0 °C'), findsOneWidget);
    expect(
      find.text('Demain : nuit plus froide que d\'habitude, chauffer 40 min plus tôt'),
      findsOneWidget,
    );
  });
}
