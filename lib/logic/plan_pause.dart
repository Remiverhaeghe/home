/// Pause du plan : tu laisses la main pendant un temps choisi, le plan ne commande plus aucune clim
/// jusqu'à la fin de la pause. Elle complète la pause automatique de trois heures après un geste.
library;

import 'dart:convert';

/// Durées proposées ; la dernière, « jusqu'à demain », se calcule avec [tomorrowMorning].
const pauseHoursChoices = [3, 8];

/// Heure à laquelle « jusqu'à demain » rend la main au plan.
const pauseMorningHour = 6;

/// Demain à 6 h, ou aujourd'hui à 6 h s'il n'est pas encore 6 h.
DateTime tomorrowMorning(DateTime pNow) {
  final vToday = DateTime(pNow.year, pNow.month, pNow.day, pauseMorningHour);

  return pNow.isBefore(vToday)
      ? vToday
      : DateTime(pNow.year, pNow.month, pNow.day + 1, pauseMorningHour);
}

/// Dit si la pause court encore à l'instant [pNow].
bool isPauseActive(DateTime? pUntil, DateTime pNow) => pUntil != null && pNow.isBefore(pUntil);

/// Contenu de `pause-plan.json`.
String pauseJson(DateTime pUntil) => jsonEncode({'jusqua': pUntil.toIso8601String()});

/// Fin de pause lue dans `pause-plan.json` ; fichier abîmé ou date illisible, aucune pause.
DateTime? parsePause(String pJson) {
  try {
    final vRoot = jsonDecode(pJson);
    final vValue = vRoot is Map<String, dynamic> ? vRoot['jusqua'] : null;

    return vValue is String ? DateTime.tryParse(vValue) : null;
  } on FormatException {
    return null;
  }
}
