import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/ui/analysis_blocks.dart';

import '../support/localized.dart';

void main() {
  testWidgets('la carte montre son titre et ses lignes, chacune avec son texte lisible', (
    pTester,
  ) async {
    await pTester.pumpWidget(
      localized(
        const Scaffold(
          body: AnalysisCard(
            icon: Icons.insights,
            color: Colors.green,
            title: 'Analyses',
            children: [
              InfoLine(icon: Icons.check, text: 'Tout va bien', textKey: Key('ligne')),
              InfoLine(icon: Icons.warning_amber, text: 'Un saut', color: Colors.orange),
            ],
          ),
        ),
      ),
    );

    expect(find.text('Analyses'), findsOneWidget);
    expect(find.byKey(const Key('ligne')), findsOneWidget);
    expect(find.text('Un saut'), findsOneWidget);
    expect(find.byIcon(Icons.insights), findsOneWidget);
    expect(find.byIcon(Icons.warning_amber), findsOneWidget);
  });
}
