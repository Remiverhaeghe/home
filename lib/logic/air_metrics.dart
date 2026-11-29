/// Lectures d'un capteur qui vont plus loin que la température : point de rosée, humidité absolue,
/// tranche d'humidité, cycles de chauffe, emplacement suspect, relevés qui se raréfient et jours
/// sans relevé. Tout vient des relevés ; les seuils sont des repères, pas des normes.
library;

import 'dart:math';

import 'reading.dart';

/// Constantes de la formule de Magnus (eau, de -45 à 60 °C).
const _magnusA = 17.62;
const _magnusB = 243.12;

/// Point de rosée en °C : la température sous laquelle l'air de la pièce condense. Null sans
/// humidité (0 %) ni valeur valable.
double? dewPoint(double pTemp, double pHumidity) {
  if (pHumidity <= 0 || pHumidity > 100 || pTemp.isNaN || pHumidity.isNaN) {
    return null;
  }
  final vGamma = log(pHumidity / 100) + _magnusA * pTemp / (_magnusB + pTemp);

  return _magnusB * vGamma / (_magnusA - vGamma);
}

/// Humidité absolue en g d'eau par m³ d'air, à partir de la pression de vapeur de Magnus.
double absoluteHumidity(double pTemp, double pHumidity) {
  final vSaturation = 6.112 * exp(_magnusA * pTemp / (_magnusB + pTemp));
  final vVapour = pHumidity / 100 * vSaturation;

  return 216.7 * vVapour / (273.15 + pTemp);
}

/// Tranche d'humidité : repères courants pour une pièce de vie ; le haut est le seuil d'alerte
/// d'humidité par défaut de l'appli.
enum HumidityBand { dry, comfortable, humid, veryHumid }

HumidityBand humidityBand(double pHumidity) {
  if (pHumidity < 30) {
    return HumidityBand.dry;
  }
  if (pHumidity <= 60) {
    return HumidityBand.comfortable;
  }

  return pHumidity < 70 ? HumidityBand.humid : HumidityBand.veryHumid;
}

/// Écart de température à partir duquel un aller-retour compte comme un cycle de chauffe.
const cycleSwing = 0.5;

/// Relevés minimum, sur la fenêtre, pour parler de cycles.
const cycleMinReadings = 6;

/// Nombre de cycles de chauffe (montée puis redescente d'au moins [pSwing] °C) sur les [pHours]
/// dernières heures.
int temperatureCycles(
  List<Reading> pReadings,
  DateTime pNow, {
  int pHours = 24,
  double pSwing = cycleSwing,
}) {
  final vStart = pNow.subtract(Duration(hours: pHours));
  final vWindow = [
    for (final vReading in pReadings)
      if (vReading.at.isAfter(vStart) && !vReading.at.isAfter(pNow)) vReading,
  ]..sort((pA, pB) => pA.at.compareTo(pB.at));
  if (vWindow.length < cycleMinReadings) {
    return 0;
  }
  var vDirection = 0;
  var vLow = vWindow.first.temp;
  var vHigh = vLow;
  var vCycles = 0;
  for (final vReading in vWindow.skip(1)) {
    final vTemp = vReading.temp;
    if (vDirection == 0) {
      vLow = min(vLow, vTemp);
      vHigh = max(vHigh, vTemp);
      if (vTemp - vLow >= pSwing) {
        vDirection = 1;
        vHigh = vTemp;
      } else if (vHigh - vTemp >= pSwing) {
        vDirection = -1;
        vLow = vTemp;
      }
    } else if (vDirection == 1) {
      vHigh = max(vHigh, vTemp);
      if (vHigh - vTemp >= pSwing) {
        vCycles++;
        vDirection = -1;
        vLow = vTemp;
      }
    } else {
      vLow = min(vLow, vTemp);
      if (vTemp - vLow >= pSwing) {
        vDirection = 1;
        vHigh = vTemp;
      }
    }
  }

  return vCycles;
}

/// Amplitude médiane sur une journée à partir de laquelle l'emplacement est suspect : une pièce de
/// vie bouge rarement de tant en un jour.
const placementRangeAlert = 10.0;

/// Relevés minimum dans une journée pour que son amplitude compte.
const placementMinDayReadings = 12;

/// Jours comptés, au minimum, pour juger l'emplacement.
const placementMinDays = 3;

/// Amplitude médiane des 7 derniers jours quand elle atteint [placementRangeAlert] ; null sinon ou
/// sans assez de jours bien relevés.
double? placementSuspicion(List<Reading> pReadings, DateTime pNow) {
  final vStart = pNow.subtract(const Duration(days: 7));
  final vDays = <String, List<double>>{};
  for (final vReading in pReadings) {
    if (vReading.at.isAfter(vStart) && !vReading.at.isAfter(pNow)) {
      vDays.putIfAbsent(_dayKey(vReading.at), () => []).add(vReading.temp);
    }
  }
  final vRanges = [
    for (final vTemps in vDays.values)
      if (vTemps.length >= placementMinDayReadings) vTemps.reduce(max) - vTemps.reduce(min),
  ]..sort();
  if (vRanges.length < placementMinDays) {
    return null;
  }
  final vMedian = vRanges[vRanges.length ~/ 2];

  return vMedian >= placementRangeAlert ? vMedian : null;
}

String _dayKey(DateTime pAt) => '${pAt.year}-${pAt.month}-${pAt.day}';

/// Relevés par jour avant lesquels on ne juge pas : en dessous, le capteur ne relève pas assez
/// souvent pour que les deux derniers jours disent quoi que ce soit.
const rateMinPerDay = 24;

/// Part des relevés d'avant en dessous de laquelle ils sont dits se raréfier.
const rateDropShare = 0.5;

/// Rapport entre le rythme des 2 derniers jours et celui des 7 jours d'avant ; null quand le
/// rythme d'avant est trop faible pour juger. Un rapport sous [rateDropShare] peut venir d'une pile
/// qui faiblit, d'un capteur trop loin du téléphone ou d'un téléphone resté loin.
double? readingRateRatio(List<Reading> pReadings, DateTime pNow) {
  final vRecentFrom = pNow.subtract(const Duration(days: 2));
  final vEarlierFrom = pNow.subtract(const Duration(days: 9));
  var vRecent = 0;
  var vEarlier = 0;
  for (final vReading in pReadings) {
    if (vReading.at.isAfter(pNow)) {
      continue;
    }
    if (vReading.at.isAfter(vRecentFrom)) {
      vRecent++;
    } else if (vReading.at.isAfter(vEarlierFrom)) {
      vEarlier++;
    }
  }
  final vEarlierPerDay = vEarlier / 7;
  if (vEarlierPerDay < rateMinPerDay) {
    return null;
  }

  return vRecent / 2 / vEarlierPerDay;
}

bool isRateDrop(double pRatio) => pRatio < rateDropShare;

/// Jours, parmi les [pDays] derniers, sans aucun relevé, à partir du premier relevé du capteur
/// (avant, ce n'est pas un trou). Le jour en cours ne compte pas : il n'est pas fini.
List<DateTime> daysWithoutReadings(List<Reading> pReadings, DateTime pNow, {int pDays = 30}) {
  if (pReadings.isEmpty) {
    return const [];
  }
  final vFirst = pReadings
      .map((pReading) => pReading.at)
      .reduce((pA, pB) => pA.isBefore(pB) ? pA : pB);
  final vToday = DateTime(pNow.year, pNow.month, pNow.day);
  final vSeen = {for (final vReading in pReadings) _dayKey(vReading.at)};
  final rMissing = <DateTime>[];
  for (var vBack = pDays; vBack >= 1; vBack--) {
    final vDay = DateTime(vToday.year, vToday.month, vToday.day - vBack);
    final vFirstDay = DateTime(vFirst.year, vFirst.month, vFirst.day);
    if (!vDay.isBefore(vFirstDay) && !vSeen.contains(_dayKey(vDay))) {
      rMissing.add(vDay);
    }
  }

  return rMissing;
}

/// Décalage à donner à un capteur pour qu'il lise comme un thermomètre de référence : la référence
/// moins son dernier relevé brut, au dixième de degré. Null sans valeur valable.
double? offsetFromReference({required double pLastRaw, required double pReference}) {
  if (pLastRaw.isNaN || pReference.isNaN || pLastRaw.isInfinite || pReference.isInfinite) {
    return null;
  }

  return ((pReference - pLastRaw) * 10).round() / 10;
}
