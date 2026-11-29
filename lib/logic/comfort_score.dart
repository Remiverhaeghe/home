/// Score de confort d'une pièce : part du temps passée dans la plage voulue pendant les plages de
/// confort du planning, sur les derniers jours. Rien n'est compté en dehors de ces plages (la nuit
/// et l'absence n'ont pas à être confortables).
library;

import 'comfort.dart';
import 'house_calendar.dart';
import 'plan.dart';
import 'reading.dart';

/// Écart toléré autour de la température de confort, en °C.
const comfortScoreBand = 1.0;

/// Au moins ce nombre de relevés comptés avant de donner un score.
const comfortScoreMinReadings = 12;

class ComfortScore {
  const ComfortScore({required this.inside, required this.counted});

  /// Relevés dans la plage voulue.
  final int inside;

  /// Relevés tombés pendant une plage de confort.
  final int counted;

  /// De 0 à 100.
  int get percent => (inside * 100 / counted).round();
}

/// Score de la pièce sur les [pDays] derniers jours à partir des relevés [pReadings] de son capteur ;
/// null quand trop peu de relevés tombent dans une plage de confort.
ComfortScore? comfortScore({
  required Room pRoom,
  required List<Reading> pReadings,
  required DateTime pNow,
  HouseCalendar? pCalendar,
  int pDays = 7,
}) {
  final vSince = pNow.subtract(Duration(days: pDays));
  var vInside = 0;
  var vCounted = 0;
  for (final vReading in pReadings) {
    if (vReading.at.isBefore(vSince) || vReading.at.isAfter(pNow)) {
      continue;
    }
    if (profileAt(pRoom.schedule, vReading.at, pCalendar: pCalendar) != ProfileKind.comfort) {
      continue;
    }
    vCounted++;
    if ((vReading.temp - pRoom.targets.comfort).abs() <= comfortScoreBand) {
      vInside++;
    }
  }

  return vCounted < comfortScoreMinReadings
      ? null
      : ComfortScore(inside: vInside, counted: vCounted);
}
