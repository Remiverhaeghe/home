/// Capteur peut-être déplacé : ses deux derniers jours ressemblent à une autre pièce que les deux
/// semaines d'avant. C'est un indice, pas une preuve : une absence ou un chauffage coupé donnent la
/// même cassure.
library;

import 'reading.dart';

/// Écart de température moyenne, en °C, entre les jours récents et la référence.
const movedTempGap = 3.0;

/// Écart d'humidité moyenne, en points.
const movedHumidityGap = 12.0;

/// Relevés minimum par jour pour compter un jour.
const movedMinPerDay = 6;

/// Jours de référence minimum.
const movedBaselineDays = 7;

class MovedSensor {
  const MovedSensor({required this.sensor, required this.tempGap, required this.humidityGap});

  final Sensor sensor;

  /// Écart des deux derniers jours à la référence, signé.
  final double tempGap;
  final double humidityGap;
}

typedef _Day = ({double temp, double humidity});

/// Moyennes par jour calendaire (clé aaaa-mm-jj) des jours ayant assez de relevés.
Map<String, _Day> _dailyMeans(List<Reading> pReadings, DateTime pFrom, DateTime pTo) {
  final vSums = <String, List<double>>{};
  for (final vReading in pReadings) {
    if (vReading.at.isBefore(pFrom) || !vReading.at.isBefore(pTo)) {
      continue;
    }
    final vKey =
        '${vReading.at.year}-${vReading.at.month.toString().padLeft(2, '0')}-'
        '${vReading.at.day.toString().padLeft(2, '0')}';
    final vList = vSums.putIfAbsent(vKey, () => [0, 0, 0]);
    vList[0] += vReading.temp;
    vList[1] += vReading.humidity;
    vList[2] += 1;
  }

  return {
    for (final vEntry in vSums.entries)
      if (vEntry.value[2] >= movedMinPerDay)
        vEntry.key: (
          temp: vEntry.value[0] / vEntry.value[2],
          humidity: vEntry.value[1] / vEntry.value[2],
        ),
  };
}

/// Capteurs dont chacun des deux derniers jours finis s'écarte de la référence des quatorze jours
/// d'avant, dans le même sens, d'au moins [movedTempGap] °C et [movedHumidityGap] points.
List<MovedSensor> movedSensors(List<Sensor> pSensors, DateTime pNow) {
  final vToday = DateTime(pNow.year, pNow.month, pNow.day);
  final vRecentFrom = vToday.subtract(const Duration(days: 2));
  final vBaseFrom = vRecentFrom.subtract(const Duration(days: 14));
  final rMoved = <MovedSensor>[];
  for (final vSensor in pSensors) {
    final vRecent = _dailyMeans(vSensor.readings, vRecentFrom, vToday).values.toList();
    final vBase = _dailyMeans(vSensor.readings, vBaseFrom, vRecentFrom).values.toList();
    if (vRecent.length < 2 || vBase.length < movedBaselineDays) {
      continue;
    }
    final vBaseTemp = vBase.fold<double>(0, (pSum, pDay) => pSum + pDay.temp) / vBase.length;
    final vBaseHumidity =
        vBase.fold<double>(0, (pSum, pDay) => pSum + pDay.humidity) / vBase.length;
    final vTempGaps = [for (final vDay in vRecent) vDay.temp - vBaseTemp];
    final vHumidityGaps = [for (final vDay in vRecent) vDay.humidity - vBaseHumidity];
    final vTempUp = vTempGaps.every((pGap) => pGap >= movedTempGap);
    final vTempDown = vTempGaps.every((pGap) => pGap <= -movedTempGap);
    final vHumidityUp = vHumidityGaps.every((pGap) => pGap >= movedHumidityGap);
    final vHumidityDown = vHumidityGaps.every((pGap) => pGap <= -movedHumidityGap);
    if ((vTempUp || vTempDown) && (vHumidityUp || vHumidityDown)) {
      rMoved.add(
        MovedSensor(
          sensor: vSensor,
          tempGap: vTempGaps.reduce((pA, pB) => pA + pB) / vTempGaps.length,
          humidityGap: vHumidityGaps.reduce((pA, pB) => pA + pB) / vHumidityGaps.length,
        ),
      );
    }
  }
  rMoved.sort((pA, pB) => pB.tempGap.abs().compareTo(pA.tempGap.abs()));

  return rMoved;
}
