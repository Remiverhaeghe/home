/// Contenu de `energie-widget.json` : l'énergie de la semaine des clims et du poêle, pour le widget
/// d'écran d'accueil. Le service d'arrière-plan l'écrit, le widget natif ne fait que le lire.
library;

import 'dart:convert';

import 'week_energy.dart';

/// JSON du widget : `{"clim": kWh, "poele": kWh}` arrondis au kWh ; null tant qu'aucune énergie
/// n'est connue, pour que le widget le dise au lieu d'afficher une roue vide.
String? energyWidgetJson(WeekEnergy pEnergy) {
  if (!pEnergy.isKnown) {
    return null;
  }

  return jsonEncode({
    'clim': (pEnergy.climKwh ?? 0).round(),
    'poele': (pEnergy.stoveKwh ?? 0).round(),
  });
}
