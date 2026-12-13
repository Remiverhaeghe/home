import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/demo/demo_app.dart';

void main() {
  testWidgets('la démo s\'ouvre sur la maison fictive et ses onglets se parcourent', (
    pTester,
  ) async {
    final vApp = await pTester.runAsync(() => buildDemoApp(DateTime(2026, 12, 13, 10)));
    await pTester.pumpWidget(vApp!);
    await pTester.pumpAndSettle();

    expect(find.text('Accueil'), findsWidgets);
    expect(
      find.byWidgetPredicate((pWidget) => pWidget is Banner && pWidget.message == 'Démo'),
      findsOneWidget,
    );

    for (final vTab in ['Appareils', 'Maison', 'Menu', 'Accueil']) {
      await pTester.tap(find.text(vTab).last);
      await pTester.pumpAndSettle();
      expect(pTester.takeException(), isNull);
    }
  });
}
