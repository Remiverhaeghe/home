import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/onecta_plan.dart';
import 'package:home/logic/plan.dart';

void main() {
  test('la raison, la température lue et la cible tiennent en une phrase', () {
    expect(
      planWhyText(PlanReason.comfort, 24.5, 18),
      'plan : confort, pièce à 24,5 °C, cible 18,0 °C',
    );
  });

  test('une température ou une cible inconnue est simplement omise', () {
    expect(planWhyText(PlanReason.windowOpen, null, null), 'plan : fenêtre ouverte');
    expect(planWhyText(PlanReason.stove, 21, null), 'plan : poêle allumé, pièce à 21,0 °C');
  });
}
