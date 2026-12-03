import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/ui/dashboard_title.dart';

import '../support/localized.dart';

void main() {
  testWidgets('titre : l\'icône puis le texte', (pTester) async {
    await pTester.pumpWidget(
      localized(
        const Scaffold(
          body: DashboardTitle(icon: Icons.home_outlined, text: 'Maison'),
        ),
      ),
    );
    expect(find.byIcon(Icons.home_outlined), findsOneWidget);
    expect(find.text('Maison'), findsOneWidget);
  });
}
