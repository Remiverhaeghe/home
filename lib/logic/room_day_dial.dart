/// Cadran de 24 h d'une pièce : la température moyenne de chaque heure de la dernière journée,
/// rangée par heure d'horloge pour qu'on lise d'un coup d'œil quand la pièce chauffe ou refroidit.
library;

import 'reading.dart';

/// Une heure n'est renseignée qu'à partir de ce nombre de relevés.
const dialMinReadings = 1;

class DayDial {
  const DayDial({required this.hours, required this.currentHour});

  /// Température moyenne de chaque heure d'horloge (0 à 23) sur les 24 dernières heures, null sans
  /// relevé.
  final List<double?> hours;

  /// Heure d'horloge en cours, repère du cadran.
  final int currentHour;

  bool get isEmpty => hours.every((pHour) => pHour == null);

  double? get lowest => _extreme((pA, pB) => pA < pB ? pA : pB);
  double? get highest => _extreme((pA, pB) => pA > pB ? pA : pB);

  double? _extreme(double Function(double, double) pPick) {
    final vValues = hours.whereType<double>();

    return vValues.isEmpty ? null : vValues.reduce(pPick);
  }
}

/// Cadran des 24 heures qui précèdent [pNow], à partir des relevés de tous les capteurs de la
/// pièce. Un relevé futur est ignoré.
DayDial dayDial(Iterable<Reading> pReadings, DateTime pNow) {
  final vHourStart = DateTime(pNow.year, pNow.month, pNow.day, pNow.hour);
  final vFrom = vHourStart.subtract(const Duration(hours: 23));
  final vSums = List<double>.filled(24, 0);
  final vCounts = List<int>.filled(24, 0);
  for (final vReading in pReadings) {
    if (vReading.at.isBefore(vFrom) || vReading.at.isAfter(pNow)) {
      continue;
    }
    vSums[vReading.at.hour] += vReading.temp;
    vCounts[vReading.at.hour]++;
  }

  return DayDial(
    hours: [
      for (var vHour = 0; vHour < 24; vHour++)
        vCounts[vHour] < dialMinReadings ? null : vSums[vHour] / vCounts[vHour],
    ],
    currentHour: pNow.hour,
  );
}
