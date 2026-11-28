/// Détection d'une absence probable : quand l'humidité de toutes les pièces reste plate pendant
/// plusieurs jours, personne n'a pris de douche ni cuisiné. C'est un indice, pas une preuve : Home
/// ne fait que proposer le mode vacances.
library;

import 'reading.dart';

/// Durée sans variation d'humidité à partir de laquelle on propose le mode vacances.
const absenceDays = 3;

/// Variation d'humidité (points de pourcentage) en dessous de laquelle une pièce est « plate » : une
/// douche ou une cuisson la dépasse en général.
const absenceFlatSpread = 4.0;

/// Vrai quand tous les capteurs intérieurs (hors [pOutdoor]) ayant des relevés sur les [absenceDays] derniers jours
/// ont une humidité plate. Exige au moins un capteur, des relevés qui couvrent toute la période et
/// un capteur encore actif (dernier relevé de moins de deux heures).
bool absenceLikely(List<Sensor> pSensors, Set<String> pOutdoor, DateTime pNow) {
  final vSince = pNow.subtract(const Duration(days: absenceDays));
  var vRooms = 0;
  for (final vSensor in pSensors) {
    if (pOutdoor.contains(vSensor.name) || vSensor.readings.isEmpty) {
      continue;
    }
    final vReadings = vSensor.readings.where((pR) => pR.at.isAfter(vSince)).toList();
    final vCovers =
        vSensor.readings.first.at.isBefore(vSince) &&
        pNow.difference(vSensor.readings.last.at) < const Duration(hours: 2);
    if (!vCovers || vReadings.length < 2) {
      return false;
    }
    final vHumidities = vReadings.map((pR) => pR.humidity);
    final vSpread =
        vHumidities.reduce((pA, pB) => pA > pB ? pA : pB) -
        vHumidities.reduce((pA, pB) => pA < pB ? pA : pB);
    if (vSpread > absenceFlatSpread) {
      return false;
    }
    vRooms++;
  }

  return vRooms > 0;
}
