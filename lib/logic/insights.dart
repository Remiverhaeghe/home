/// Analyses d'une pièce sur ses relevés : comparaison des périodes, temps de chauffe, vitesse de
/// refroidissement, heures extrêmes. Tout se calcule sur les relevés réels ; les durées ne comptent
/// que sur des relevés rapprochés (écart sous [maxGap]).
library;

import 'analysis.dart' show maxGap;
import 'reading.dart';

/// Gain de température dont on mesure le temps de chauffe.
const heatingRise = 3.0;

/// Baisse tolérée pendant une montée avant de la considérer comme interrompue.
const _riseSlack = 0.2;

/// Une période comparée à la précédente, de même durée.
class PeriodChange {
  const PeriodChange({required this.days, required this.temp, this.previousTemp, this.humidity});

  final int days;

  /// Température moyenne de la période, null sans relevé.
  final double? temp;
  final double? previousTemp;
  final double? humidity;

  /// Écart avec la période d'avant, null quand l'une des deux n'a aucun relevé.
  double? get delta => temp == null || previousTemp == null ? null : temp! - previousTemp!;
}

double? _mean(Iterable<double> pValues) {
  var vSum = 0.0;
  var vCount = 0;
  for (final vValue in pValues) {
    vSum += vValue;
    vCount++;
  }

  return vCount == 0 ? null : vSum / vCount;
}

/// Semaine, mois (30 jours) et année (365 jours) comparés chacun à la période d'avant.
List<PeriodChange> periodChanges(List<Reading> pReadings, DateTime pNow) => [
  for (final vDays in const [7, 30, 365]) _change(pReadings, pNow, vDays),
];

PeriodChange _change(List<Reading> pReadings, DateTime pNow, int pDays) {
  final vStart = pNow.subtract(Duration(days: pDays));
  final vBefore = pNow.subtract(Duration(days: pDays * 2));
  final vThis = pReadings.where((pR) => pR.at.isAfter(vStart) && !pR.at.isAfter(pNow));
  final vPrevious = pReadings.where((pR) => pR.at.isAfter(vBefore) && !pR.at.isAfter(vStart));

  return PeriodChange(
    days: pDays,
    temp: _mean(vThis.map((pR) => pR.temp)),
    previousTemp: _mean(vPrevious.map((pR) => pR.temp)),
    humidity: _mean(vThis.map((pR) => pR.humidity)),
  );
}

/// Temps médian pour gagner [heatingRise] °C et nombre de montées mesurées.
class HeatingTime {
  const HeatingTime({required this.median, required this.count});

  final Duration median;
  final int count;
}

/// Temps de chauffe : pour chaque montée qui gagne [heatingRise] °C sans trou dans les relevés,
/// la durée entre le point bas et le but ; renvoie la médiane. Null sans montée complète.
HeatingTime? heatingTime(List<Reading> pReadings) {
  final vDurations = <Duration>[];
  var vStart = 0;
  for (var vIndex = 1; vIndex < pReadings.length; vIndex++) {
    final vBase = pReadings[vStart];
    final vCurrent = pReadings[vIndex];
    final vGap = vCurrent.at.difference(pReadings[vIndex - 1].at) > maxGap;
    if (vGap || vCurrent.temp < vBase.temp - _riseSlack) {
      vStart = vIndex;
    } else if (vCurrent.temp - vBase.temp >= heatingRise) {
      vDurations.add(vCurrent.at.difference(vBase.at));
      vStart = vIndex;
    } else if (vCurrent.temp < vBase.temp) {
      vStart = vIndex;
    }
  }
  if (vDurations.isEmpty) {
    return null;
  }
  vDurations.sort();

  return HeatingTime(median: vDurations[vDurations.length ~/ 2], count: vDurations.length);
}

/// Baisse moyenne de température, en °C par heure, quand la pièce se refroidit : sur les relevés
/// rapprochés qui descendent sans remonter. Null sans baisse mesurable (une heure et 0,3 °C).
double? coolingRate(List<Reading> pReadings) {
  var vDrop = 0.0;
  var vHours = 0.0;
  var vStart = 0;
  void close(int pEnd) {
    final vSpan = pReadings[pEnd].at.difference(pReadings[vStart].at);
    final vFall = pReadings[vStart].temp - pReadings[pEnd].temp;
    if (vSpan >= const Duration(hours: 1) && vFall >= 0.3) {
      vDrop += vFall;
      vHours += vSpan.inMinutes / 60;
    }
  }

  for (var vIndex = 1; vIndex < pReadings.length; vIndex++) {
    final vGap = pReadings[vIndex].at.difference(pReadings[vIndex - 1].at) > maxGap;
    final vRose = pReadings[vIndex].temp > pReadings[vIndex - 1].temp;
    if (vGap || vRose) {
      close(vIndex - 1);
      vStart = vIndex;
    }
  }
  close(pReadings.length - 1);

  return vHours == 0 ? null : vDrop / vHours;
}

/// Heures de la journée où la pièce est en moyenne la plus froide et la plus humide.
class ExtremeHours {
  const ExtremeHours({
    required this.coldestHour,
    required this.coldestTemp,
    required this.dampestHour,
    required this.dampestHumidity,
  });

  final int coldestHour;
  final double coldestTemp;
  final int dampestHour;
  final double dampestHumidity;
}

/// Moyennes par heure de la journée sur tous les relevés ; null sans relevé.
ExtremeHours? extremeHours(List<Reading> pReadings) {
  if (pReadings.isEmpty) {
    return null;
  }
  final vTemps = List.generate(24, (_) => <double>[]);
  final vHumidities = List.generate(24, (_) => <double>[]);
  for (final vReading in pReadings) {
    vTemps[vReading.at.hour].add(vReading.temp);
    vHumidities[vReading.at.hour].add(vReading.humidity);
  }
  var vCold = -1;
  var vDamp = -1;
  double? vColdMean;
  double? vDampMean;
  for (var vHour = 0; vHour < 24; vHour++) {
    final vTemp = _mean(vTemps[vHour]);
    final vHumidity = _mean(vHumidities[vHour]);
    if (vTemp != null && (vColdMean == null || vTemp < vColdMean)) {
      vCold = vHour;
      vColdMean = vTemp;
    }
    if (vHumidity != null && (vDampMean == null || vHumidity > vDampMean)) {
      vDamp = vHour;
      vDampMean = vHumidity;
    }
  }

  return ExtremeHours(
    coldestHour: vCold,
    coldestTemp: vColdMean!,
    dampestHour: vDamp,
    dampestHumidity: vDampMean!,
  );
}

/// Vitesse de refroidissement d'une pièce, en °C par heure.
class CoolingRoom {
  const CoolingRoom({required this.room, required this.rate});

  final String room;
  final double rate;
}

/// Pièces rangées de celle qui perd la chaleur le plus vite à la plus lente, d'après les relevés
/// de leurs capteurs. [pRooms] associe une pièce aux relevés de ses capteurs ; celles sans baisse
/// mesurable sont laissées de côté.
List<CoolingRoom> coolingRanking(Map<String, List<Reading>> pRooms) {
  final rRanking = <CoolingRoom>[];
  for (final vEntry in pRooms.entries) {
    final vRate = coolingRate(vEntry.value);
    if (vRate != null) {
      rRanking.add(CoolingRoom(room: vEntry.key, rate: vRate));
    }
  }
  rRanking.sort((pA, pB) => pB.rate.compareTo(pA.rate));

  return rRanking;
}
