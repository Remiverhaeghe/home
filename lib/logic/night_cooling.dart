/// Vitesse de refroidissement d'une pièce la nuit, quand rien ne la chauffe : un repère de ses
/// déperditions, à comparer d'une pièce à l'autre ou avant et après des travaux.
library;

import 'reading.dart';

/// Nuits regardées, de 0 h à 6 h.
const coolingNightFrom = 0;
const coolingNightTo = 6;

/// Relevés exigés dans une nuit, et durée couverte (en heures), pour la juger.
const coolingMinReadings = 12;
const coolingMinSpanHours = 4;

/// Au-delà de cette remontée (°C) pendant la nuit, la pièce a été chauffée : la nuit est écartée.
const coolingMaxRise = 0.3;

/// Écart minimal avec l'extérieur (°C) pour ramener la vitesse à un degré d'écart.
const coolingMinGap = 3.0;

/// Résultat pour un capteur.
class NightCooling {
  const NightCooling({required this.perHour, required this.nights, this.perDegree});

  /// Perte de température médiane des nuits retenues, en °C par heure (positive quand ça baisse).
  final double perHour;

  /// Nombre de nuits retenues.
  final int nights;

  /// La même perte ramenée à un degré d'écart avec l'extérieur ; null sans température extérieure.
  final double? perDegree;
}

double _median(List<double> pValues) {
  final vSorted = [...pValues]..sort();
  final vMiddle = vSorted.length ~/ 2;

  return vSorted.length.isOdd ? vSorted[vMiddle] : (vSorted[vMiddle - 1] + vSorted[vMiddle]) / 2;
}

/// Pente des moindres carrés, en °C par heure.
double _slope(List<Reading> pReadings) {
  final vStart = pReadings.first.at;
  var vSumX = 0.0;
  var vSumY = 0.0;
  var vSumXY = 0.0;
  var vSumXX = 0.0;
  for (final vReading in pReadings) {
    final vX = vReading.at.difference(vStart).inMinutes / 60;
    vSumX += vX;
    vSumY += vReading.temp;
    vSumXY += vX * vReading.temp;
    vSumXX += vX * vX;
  }
  final vCount = pReadings.length;
  final vDenominator = vCount * vSumXX - vSumX * vSumX;

  return vDenominator == 0 ? 0 : (vCount * vSumXY - vSumX * vSumY) / vDenominator;
}

/// Refroidissement des [pDays] dernières nuits terminées avant [pNow] ; null sans deux nuits
/// exploitables. [pOutdoor] donne la température extérieure à un instant, quand on la connaît.
NightCooling? nightCooling(
  List<Reading> pReadings,
  DateTime pNow, {
  int pDays = 14,
  double? Function(DateTime pAt)? pOutdoor,
}) {
  final vRates = <double>[];
  final vPerDegree = <double>[];
  final vToday = DateTime(pNow.year, pNow.month, pNow.day);
  for (var vBack = 0; vBack <= pDays; vBack++) {
    final vFrom = DateTime(vToday.year, vToday.month, vToday.day - vBack, coolingNightFrom);
    final vTo = DateTime(vToday.year, vToday.month, vToday.day - vBack, coolingNightTo);
    if (vTo.isAfter(pNow)) {
      continue;
    }
    final vNight = [
      for (final vReading in pReadings)
        if (!vReading.at.isBefore(vFrom) && !vReading.at.isAfter(vTo)) vReading,
    ];
    if (vNight.length < coolingMinReadings ||
        vNight.last.at.difference(vNight.first.at).inMinutes < coolingMinSpanHours * 60) {
      continue;
    }
    final vFirst = vNight.first.temp;
    if (vNight.any((pReading) => pReading.temp > vFirst + coolingMaxRise)) {
      continue;
    }
    final vRate = -_slope(vNight);
    if (vRate <= 0) {
      continue;
    }
    vRates.add(vRate);
    if (pOutdoor != null) {
      final vGaps = <double>[];
      for (final vReading in vNight) {
        final vOutside = pOutdoor(vReading.at);
        if (vOutside != null) {
          vGaps.add(vReading.temp - vOutside);
        }
      }
      if (vGaps.isNotEmpty) {
        final vMean = vGaps.reduce((pA, pB) => pA + pB) / vGaps.length;
        if (vMean >= coolingMinGap) {
          vPerDegree.add(vRate / vMean);
        }
      }
    }
  }
  if (vRates.length < 2) {
    return null;
  }

  return NightCooling(
    perHour: _median(vRates),
    nights: vRates.length,
    perDegree: vPerDegree.length >= 2 ? _median(vPerDegree) : null,
  );
}
