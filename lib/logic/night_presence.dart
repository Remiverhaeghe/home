/// Présence probable dans une pièce la nuit, d'après la courbe : une chambre occupée gagne un peu de
/// chaleur et d'humidité pendant la nuit sans chauffage. Un indicateur, jamais une mesure : une
/// pièce voisine chauffée ou une fenêtre donnent des courbes proches.
library;

import 'reading.dart';

/// Nuit regardée : de 23 h la veille à 7 h.
const presenceNightStartHour = 23;
const presenceNightEndHour = 7;

/// Gains minimaux pendant la nuit pour la dire occupée.
const presenceMinHumidityRise = 3.0;
const presenceMinTempRise = 0.2;

/// Au-delà, la pièce a été chauffée : la nuit ne compte pas.
const presenceMaxTempRise = 2.0;

/// Relevés exigés dans une nuit.
const presenceMinReadings = 24;

/// Nuits jugées et nuits qui ressemblent à une présence.
class NightPresence {
  const NightPresence({required this.judged, required this.likely});

  final int judged;
  final int likely;
}

/// Bilan des [pNights] dernières nuits terminées avant [pNow] ; null sans trois nuits jugées.
NightPresence? nightPresence(List<Reading> pReadings, DateTime pNow, {int pNights = 7}) {
  var vJudged = 0;
  var vLikely = 0;
  final vToday = DateTime(pNow.year, pNow.month, pNow.day);
  for (var vBack = 0; vBack < pNights + 1 && vJudged < pNights; vBack++) {
    final vEnd = DateTime(vToday.year, vToday.month, vToday.day - vBack, presenceNightEndHour);
    if (vEnd.isAfter(pNow)) {
      continue;
    }
    final vStart = DateTime(vEnd.year, vEnd.month, vEnd.day - 1, presenceNightStartHour);
    final vNight = [
      for (final vReading in pReadings)
        if (!vReading.at.isBefore(vStart) && !vReading.at.isAfter(vEnd)) vReading,
    ];
    if (vNight.length < presenceMinReadings) {
      continue;
    }
    vJudged++;
    final vTempRise = vNight.last.temp - vNight.first.temp;
    final vHumidityRise =
        vNight.map((pReading) => pReading.humidity).reduce((pA, pB) => pA > pB ? pA : pB) -
        vNight.first.humidity;
    if (vTempRise >= presenceMinTempRise &&
        vTempRise <= presenceMaxTempRise &&
        vHumidityRise >= presenceMinHumidityRise) {
      vLikely++;
    }
  }

  return vJudged < 3 ? null : NightPresence(judged: vJudged, likely: vLikely);
}
