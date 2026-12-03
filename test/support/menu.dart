import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Ouvre le menu depuis l'écran des capteurs et touche une tuile.
Future<void> openMenuEntry(WidgetTester pTester, String pLabel) async {
  await pTester.tap(find.byKey(const Key('sensors-menu')));
  await pTester.pumpAndSettle();
  final vEntry = find.byKey(Key('menu-$pLabel'));
  await pTester.ensureVisible(vEntry);
  await pTester.pumpAndSettle();
  await pTester.tap(vEntry);
  await pTester.pumpAndSettle();
}

/// Ouvre le menu et dit si une tuile y figure ; le menu est refermé ensuite.
Future<bool> menuHas(WidgetTester pTester, String pLabel) async {
  await pTester.tap(find.byKey(const Key('sensors-menu')));
  await pTester.pumpAndSettle();
  final vFound = find.byKey(Key('menu-$pLabel')).evaluate().isNotEmpty;
  await goBack(pTester);

  return vFound;
}

/// Revient à l'écran d'avant : le bouton de retour de la barre, sinon la pile de navigation.
Future<void> goBack(WidgetTester pTester) async {
  final vButton = find.byTooltip('Retour');
  if (vButton.evaluate().isNotEmpty) {
    await pTester.tap(vButton.first);
  } else {
    pTester.state<NavigatorState>(find.byType(Navigator).first).pop();
  }
  await pTester.pumpAndSettle();
}
