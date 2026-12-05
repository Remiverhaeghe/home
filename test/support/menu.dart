import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Ouvre le menu et touche une tuile : par le bouton de l'écran des capteurs quand il y est, sinon
/// par l'onglet Menu de la barre du bas.
Future<void> openMenu(WidgetTester pTester) async {
  final vButton = find.byKey(const Key('sensors-menu'));
  await pTester.tap(vButton.evaluate().isNotEmpty ? vButton : find.byKey(const Key('tab-menu')));
  await pTester.pumpAndSettle();
}

/// Cherche l'entrée [pLabel] : dans le menu, sinon en tête de l'onglet Appareils ou Maison, où les
/// familles sorties du menu ont leur place. Renvoie le bouton à toucher, ou null.
Future<Finder?> _findEntry(WidgetTester pTester, String pLabel) async {
  await openMenu(pTester);
  final vInMenu = find.byKey(Key('menu-$pLabel'));
  if (vInMenu.evaluate().isNotEmpty) {
    return vInMenu;
  }
  for (final vTab in ['tab-sensors', 'tab-rooms']) {
    final vTabButton = find.byKey(Key(vTab));
    if (vTabButton.evaluate().isEmpty) {
      continue;
    }
    await pTester.tap(vTabButton);
    await pTester.pumpAndSettle();
    final vTile = find.byKey(Key('menu-tile-$pLabel'));
    if (vTile.evaluate().isNotEmpty) {
      return vTile;
    }
    final vText = find.widgetWithText(ListTile, pLabel);
    if (vText.evaluate().isNotEmpty) {
      return vText.first;
    }
  }

  return null;
}

/// Ouvre l'écran d'une entrée du menu, ou de l'onglet où elle se trouve.
Future<void> openMenuEntry(WidgetTester pTester, String pLabel) async {
  // « Les pièces » est l'onglet Maison lui-même
  if (pLabel == 'Les pièces' && find.byKey(const Key('tab-rooms')).evaluate().isNotEmpty) {
    await pTester.tap(find.byKey(const Key('tab-rooms')));
    await pTester.pumpAndSettle();

    return;
  }
  final vEntry = await _findEntry(pTester, pLabel);
  expect(vEntry, isNotNull, reason: 'entrée « $pLabel » introuvable');
  await pTester.ensureVisible(vEntry!);
  await pTester.pumpAndSettle();
  await pTester.tap(vEntry);
  await pTester.pumpAndSettle();
}

/// Dit si une entrée figure au menu ou dans l'onglet qui l'a reprise ; on revient ensuite aux
/// appareils.
Future<bool> menuHas(WidgetTester pTester, String pLabel) async {
  final vFound = await _findEntry(pTester, pLabel) != null;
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
