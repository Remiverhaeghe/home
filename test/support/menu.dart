import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Ouvre le menu et touche une tuile : par le bouton de l'écran des capteurs quand il y est, sinon
/// par l'onglet Menu de la barre du bas.
Future<void> openMenu(WidgetTester pTester) async {
  final vButton = find.byKey(const Key('sensors-menu'));
  await pTester.tap(vButton.evaluate().isNotEmpty ? vButton : find.byKey(const Key('tab-menu')));
  await pTester.pumpAndSettle();
}

/// Ouvre le menu depuis l'écran des capteurs et touche une tuile.
Future<void> openMenuEntry(WidgetTester pTester, String pLabel) async {
  await openMenu(pTester);
  final vEntry = find.byKey(Key('menu-$pLabel'));
  await pTester.ensureVisible(vEntry);
  await pTester.pumpAndSettle();
  await pTester.tap(vEntry);
  await pTester.pumpAndSettle();
}

/// Ouvre le menu et dit si une tuile y figure ; le menu est refermé ensuite.
Future<bool> menuHas(WidgetTester pTester, String pLabel) async {
  await openMenu(pTester);
  final vFound = find.byKey(Key('menu-$pLabel')).evaluate().isNotEmpty;
  final vTab = find.byKey(const Key('tab-sensors'));
  if (vTab.evaluate().isNotEmpty) {
    await pTester.tap(vTab);
    await pTester.pumpAndSettle();

    return vFound;
  }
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

/// Revient d'un écran ouvert par le menu jusqu'à celui des capteurs : retour, puis l'onglet
/// Capteurs de la barre du bas quand l'appli en a une (le menu y est un onglet, plus une page).
Future<void> goBackToSensors(WidgetTester pTester) async {
  await goBack(pTester);
  final vTab = find.byKey(const Key('tab-sensors'));
  if (vTab.evaluate().isNotEmpty) {
    await pTester.tap(vTab);
    await pTester.pumpAndSettle();
  }
}
