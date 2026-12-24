/// Températures écrites en °C dans un texte déjà composé (journal des commandes, chronologie) :
/// le texte garde le °C d'origine dans le fichier et se relit dans l'unité choisie à l'affichage.
library;

import 'units.dart';

final _celsius = RegExp(r'(écart de |chute de )?(-?\d+(?:[.,]\d+)?) °C');

/// [pText] avec ses températures en °C exprimées dans les unités [pUnits]. Après « écart de » ou
/// « chute de », c'est un écart : seul le facteur change, pas le décalage de 32. En °C, le texte
/// reste tel quel.
String localizeTemperatures(String pText, Units pUnits) {
  if (!pUnits.isFahrenheit) {
    return pText;
  }

  return pText.replaceAllMapped(_celsius, (pMatch) {
    final vValue = double.parse(pMatch.group(2)!.replaceAll(',', '.'));
    final vPrefix = pMatch.group(1);
    if (vPrefix != null) {
      return '$vPrefix${pUnits.deltaFromCelsius(vValue).toStringAsFixed(1).replaceAll('.', pUnits.locale == 'fr' ? ',' : '.')} °F';
    }

    return pUnits.temp(vValue);
  });
}
