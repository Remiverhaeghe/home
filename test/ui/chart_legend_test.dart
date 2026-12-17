import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/ui/chart_legend.dart';

void main() {
  testWidgets('chaque repère de la légende a son dessin et son mot', (pTester) async {
    await pTester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: ChartLegend(
            items: [
              LegendItem(LegendMark.line, 'Heures creuses', color: Colors.green),
              LegendItem(LegendMark.thinLine, 'Dehors'),
              LegendItem(LegendMark.underline, 'Maintenant'),
              LegendItem(LegendMark.outline, 'Heure en cours'),
              LegendItem(LegendMark.block, 'Pas de relevé'),
              LegendItem(LegendMark.ramp, 'Froid → chaud'),
            ],
          ),
        ),
      ),
    );

    for (final vLabel in [
      'Heures creuses',
      'Dehors',
      'Maintenant',
      'Heure en cours',
      'Pas de relevé',
      'Froid → chaud',
    ]) {
      expect(find.text(vLabel), findsOneWidget);
    }
    expect(
      find.descendant(of: find.byType(ChartLegend), matching: find.byType(DecoratedBox)),
      findsNWidgets(6),
    );
  });
}
