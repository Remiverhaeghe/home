/// Conseils tirés des prévisions météo : nuit plus froide que d'habitude, gel, journée chaude, bon
/// moment pour aérer, poêle ou clim demain, fin de mois corrigée du froid à venir. Chaque calcul est
/// une aide à la décision avec ses hypothèses écrites en clair ; aucun ne commande un appareil.
library;

import 'air_metrics.dart';
import 'energy_insights.dart';
import 'reading.dart';

/// Nuit : de 22 h à 8 h.
const nightFromHour = 22;
const nightToHour = 8;

/// Écart au froid habituel de la nuit à partir duquel Home conseille de chauffer plus tôt, en °C.
const colderNightGap = 3.0;

/// Relevés minimum pour compter une nuit.
const nightMinReadingsForAdvice = 6;

/// Nuits minimum pour connaître le froid habituel.
const usualNightsNeeded = 3;

class PreheatAdvice {
  const PreheatAdvice({
    required this.forecastMin,
    required this.usualMin,
    required this.extraMinutes,
  });

  /// Minimum extérieur prévu cette nuit.
  final double forecastMin;

  /// Minimum habituel des sept dernières nuits.
  final double usualMin;

  /// Avance conseillée sur l'heure de départ du chauffage, au multiple de 5 minutes.
  final int extraMinutes;

  double get gap => usualMin - forecastMin;
}

DateTime _nightStart(DateTime pNow) => pNow.hour < nightToHour
    ? DateTime(pNow.year, pNow.month, pNow.day - 1, nightFromHour)
    : DateTime(pNow.year, pNow.month, pNow.day, nightFromHour);

double? _nightMin(List<Reading> pReadings, DateTime pStart) {
  final vEnd = pStart.add(const Duration(hours: 10));
  final vIn = [
    for (final vReading in pReadings)
      if (!vReading.at.isBefore(pStart) && vReading.at.isBefore(vEnd)) vReading.temp,
  ];
  if (vIn.length < nightMinReadingsForAdvice) {
    return null;
  }

  return vIn.reduce((pA, pB) => pA < pB ? pA : pB);
}

/// Nuit à venir plus froide que d'habitude : avance conseillée sur le chauffage, 10 minutes par degré
/// d'écart, entre 15 et 60 minutes. Null sans prévision de la nuit, sans trois nuits d'archive, ou
/// quand l'écart reste sous [colderNightGap].
PreheatAdvice? preheatAdvice({
  required List<Reading> pForecast,
  required List<Reading> pArchive,
  required DateTime pNow,
}) {
  final vStart = _nightStart(pNow);
  final vForecastMin = _nightMin(pForecast, vStart);
  if (vForecastMin == null) {
    return null;
  }
  final vPast = <double>[];
  for (var vBack = 1; vBack <= 7; vBack++) {
    final vMin = _nightMin(pArchive, vStart.subtract(Duration(days: vBack)));
    if (vMin != null) {
      vPast.add(vMin);
    }
  }
  if (vPast.length < usualNightsNeeded) {
    return null;
  }
  final vUsual = vPast.reduce((pA, pB) => pA + pB) / vPast.length;
  final vGap = vUsual - vForecastMin;
  if (vGap < colderNightGap) {
    return null;
  }
  final vMinutes = ((vGap * 10 / 5).round() * 5).clamp(15, 60).toInt();

  return PreheatAdvice(forecastMin: vForecastMin, usualMin: vUsual, extraMinutes: vMinutes);
}

/// Un jour et son extrême prévu.
typedef DayExtreme = ({DateTime day, double value});

List<DayExtreme> _dayExtremes(
  List<Reading> pForecast,
  DateTime pNow,
  int pDays, {
  required bool pMax,
  required bool Function(double) pKeep,
}) {
  final vToday = DateTime(pNow.year, pNow.month, pNow.day);
  final vByDay = <DateTime, double>{};
  for (final vReading in pForecast) {
    final vDay = DateTime(vReading.at.year, vReading.at.month, vReading.at.day);
    if (vDay.isBefore(vToday) || !vDay.isBefore(vToday.add(Duration(days: pDays)))) {
      continue;
    }
    final vKnown = vByDay[vDay];
    final vBetter = vKnown == null || (pMax ? vReading.temp > vKnown : vReading.temp < vKnown);
    if (vBetter) {
      vByDay[vDay] = vReading.temp;
    }
  }
  final vDays = vByDay.keys.where((pDay) => pKeep(vByDay[pDay]!)).toList()..sort();

  return [for (final vDay in vDays) (day: vDay, value: vByDay[vDay]!)];
}

/// Seuil de gel de l'air extérieur, en °C.
const frostForecastAt = 0.0;

/// Journées des [pDays] prochains jours (aujourd'hui compris) dont le minimum prévu est au gel.
List<DayExtreme> frostAhead(List<Reading> pForecast, DateTime pNow, {int pDays = 3}) =>
    _dayExtremes(pForecast, pNow, pDays, pMax: false, pKeep: (pValue) => pValue <= frostForecastAt);

/// Température à partir de laquelle une journée est dite chaude, en °C.
const hotDayAt = 30.0;

/// Journées des [pDays] prochains jours dont le maximum prévu atteint [hotDayAt].
List<DayExtreme> hotDaysAhead(List<Reading> pForecast, DateTime pNow, {int pDays = 3}) =>
    _dayExtremes(pForecast, pNow, pDays, pMax: true, pKeep: (pValue) => pValue >= hotDayAt);

/// Heures d'aération possibles : de 8 h à 21 h.
const airingFromHour = 8;
const airingToHour = 21;

/// Écart d'humidité absolue minimum (g/m³) entre l'intérieur et l'extérieur pour qu'aérer serve.
const airingMinGap = 1.0;

class AiringWindow {
  const AiringWindow({required this.at, required this.outside, required this.inside});

  final DateTime at;

  /// Humidité absolue extérieure prévue à cette heure, en g/m³.
  final double outside;

  /// Humidité absolue de la pièce, en g/m³.
  final double inside;
}

/// Heure des prochaines 24 h où l'air extérieur est le plus sec, entre 8 h et 21 h, si elle est au
/// moins [airingMinGap] g/m³ plus sèche que la pièce ; null sinon (l'aération ne la sécherait pas).
AiringWindow? bestAiringHour(List<Reading> pForecast, Reading pRoom, DateTime pNow) {
  final vInside = absoluteHumidity(pRoom.temp, pRoom.humidity);
  final vLimit = pNow.add(const Duration(hours: 24));
  AiringWindow? rBest;
  for (final vReading in pForecast) {
    final vHour = vReading.at.hour;
    if (vReading.at.isBefore(pNow) ||
        !vReading.at.isBefore(vLimit) ||
        vHour < airingFromHour ||
        vHour > airingToHour) {
      continue;
    }
    final vOutside = absoluteHumidity(vReading.temp, vReading.humidity);
    if (rBest == null || vOutside < rBest.outside) {
      rBest = AiringWindow(at: vReading.at, outside: vOutside, inside: vInside);
    }
  }

  return rBest != null && rBest.inside - rBest.outside >= airingMinGap ? rBest : null;
}

/// Heures de la nuit où ouvrir rafraîchit une pièce : de 21 h à 7 h.
const coolingFromHour = 21;
const coolingToHour = 7;

/// Température de la pièce à partir de laquelle Home conseille de la rafraîchir la nuit, en °C.
const roomHotAt = 24.0;

/// Écart minimum entre la pièce et l'air extérieur prévu pour que l'ouvrir serve, en °C.
const coolingMinGap = 3.0;

class CoolingWindow {
  const CoolingWindow({required this.at, required this.outside, required this.inside});

  final DateTime at;

  /// Température extérieure prévue à cette heure, en °C.
  final double outside;

  /// Dernière température de la pièce, en °C.
  final double inside;
}

/// Heure la plus fraîche des prochaines 24 h, entre 21 h et 7 h, pour ouvrir une pièce chaude : la
/// pièce doit être à [roomHotAt] ou plus et l'air dehors d'au moins [coolingMinGap] de moins. Null
/// sinon. Ne tient pas compte de l'humidité ni du vent.
CoolingWindow? bestCoolingHour(List<Reading> pForecast, Reading pRoom, DateTime pNow) {
  if (pRoom.temp < roomHotAt) {
    return null;
  }
  final vLimit = pNow.add(const Duration(hours: 24));
  CoolingWindow? rBest;
  for (final vReading in pForecast) {
    final vHour = vReading.at.hour;
    final vNight = vHour >= coolingFromHour || vHour <= coolingToHour;
    if (vReading.at.isBefore(pNow) || !vReading.at.isBefore(vLimit) || !vNight) {
      continue;
    }
    if (rBest == null || vReading.temp < rBest.outside) {
      rBest = CoolingWindow(at: vReading.at, outside: vReading.temp, inside: pRoom.temp);
    }
  }

  return rBest != null && rBest.inside - rBest.outside >= coolingMinGap ? rBest : null;
}

enum HeatChoice { stove, ac }

class HeatComparison {
  const HeatComparison({
    required this.choice,
    required this.stoveCost,
    required this.acCost,
    required this.cop,
  });

  final HeatChoice choice;

  /// Coût du kWh de chaleur par le poêle et par la clim, en euros.
  final double stoveCost;
  final double acCost;

  /// Rendement supposé de la clim à la température prévue.
  final double cop;
}

/// Rendement du poêle à pellets, supposé.
const stoveEfficiency = 0.9;

/// Rendement supposé d'une pompe à chaleur selon la température extérieure moyenne : il baisse avec
/// le froid. Valeurs prudentes d'ordre de grandeur, pas une mesure de la clim de la maison.
double acCopAt(double pOutdoor) => pOutdoor <= -5
    ? 1.8
    : pOutdoor <= 2
    ? 2.3
    : pOutdoor <= 7
    ? 3.0
    : 3.8;

/// Moyenne des températures prévues dans les prochaines 24 h ; null sans prévision.
double? nextDayMean(List<Reading> pForecast, DateTime pNow) {
  final vLimit = pNow.add(const Duration(hours: 24));
  final vTemps = [
    for (final vReading in pForecast)
      if (!vReading.at.isBefore(pNow) && vReading.at.isBefore(vLimit)) vReading.temp,
  ];

  return vTemps.length < 6 ? null : vTemps.reduce((pA, pB) => pA + pB) / vTemps.length;
}

/// Poêle ou clim pour chauffer demain, au coût du kWh de chaleur : pellets sur le rendement du poêle,
/// électricité sur le rendement supposé de la clim à la température moyenne prévue.
HeatComparison? stoveOrAc(FuelPrices? pPrices, double? pMeanTemp) {
  if (pPrices == null || pMeanTemp == null) {
    return null;
  }
  final vCop = acCopAt(pMeanTemp);
  final vStove = pPrices.pellet / stoveEfficiency;
  final vAc = pPrices.electric / vCop;

  return HeatComparison(
    choice: vStove <= vAc ? HeatChoice.stove : HeatChoice.ac,
    stoveCost: vStove,
    acCost: vAc,
    cop: vCop,
  );
}

/// Base des degrés-jours de chauffage, en °C.
const degreeDayBase = 18.0;

/// Températures moyennes par jour (au moins 12 relevés) des relevés donnés.
Map<DateTime, double> dailyMeanTemps(List<Reading> pReadings) {
  final vSums = <DateTime, List<double>>{};
  for (final vReading in pReadings) {
    final vDay = DateTime(vReading.at.year, vReading.at.month, vReading.at.day);
    final vList = vSums.putIfAbsent(vDay, () => [0, 0]);
    vList[0] += vReading.temp;
    vList[1] += 1;
  }

  return {
    for (final vEntry in vSums.entries)
      if (vEntry.value[1] >= 12) vEntry.key: vEntry.value[0] / vEntry.value[1],
  };
}

double _degreeDays(Iterable<double> pMeans) => pMeans.isEmpty
    ? 0
    : pMeans.fold<double>(0, (pSum, pMean) => pSum + (degreeDayBase - pMean).clamp(0, 100)) /
          pMeans.length;

class CorrectedForecast {
  const CorrectedForecast({required this.projected, required this.factor});

  final double projected;

  /// Rapport entre le froid prévu et le froid déjà vu ce mois-ci (1 = pareil).
  final double factor;
}

/// Fin de mois corrigée du froid à venir : la dépense par jour déjà observée est multipliée, pour les
/// jours restants, par le rapport des degrés-jours prévus (les jours de prévision) aux degrés-jours
/// déjà vus depuis le 1er. Hypothèse : les jours restants ressemblent aux jours prévus. Null quand
/// le mois n'a pas encore connu de froid mesurable ou qu'il manque des jours de prévision.
CorrectedForecast? correctedMonthEnd({
  required double pSpent,
  required double pDaysElapsed,
  required int pDaysInMonth,
  required List<Reading> pArchive,
  required List<Reading> pForecast,
  required DateTime pNow,
}) {
  final vFirst = DateTime(pNow.year, pNow.month);
  final vToday = DateTime(pNow.year, pNow.month, pNow.day);
  final vSeen = [
    for (final vEntry in dailyMeanTemps(pArchive).entries)
      if (!vEntry.key.isBefore(vFirst) && vEntry.key.isBefore(vToday)) vEntry.value,
  ];
  final vAhead = [
    for (final vEntry in dailyMeanTemps(pForecast).entries)
      if (!vEntry.key.isBefore(vToday)) vEntry.value,
  ];
  if (vSeen.length < 3 || vAhead.length < 2) {
    return null;
  }
  final vSeenDd = _degreeDays(vSeen);
  if (vSeenDd < 1) {
    return null;
  }
  final vFactor = (_degreeDays(vAhead) / vSeenDd).clamp(0.3, 3.0).toDouble();
  final vRemaining = pDaysInMonth - pDaysElapsed;
  final vRate = pSpent / pDaysElapsed;

  return CorrectedForecast(projected: pSpent + vRate * vRemaining * vFactor, factor: vFactor);
}
