/// Comparaison d'une saison de chauffe à la précédente, pièce par pièce, sur la même durée : la
/// température moyenne et le nombre de jours dont la moyenne reste sous 18 °C. Les relevés
/// gardés par l'appli sont la seule source : une saison archivée ne se compare plus.
library;

import 'energy_insights.dart';
import 'forecast_advice.dart';
import 'reading.dart';

/// Jours complets minimum, dans chaque saison, pour comparer.
const seasonCompareMinDays = 7;

/// Moyenne journalière sous laquelle un jour compte comme frais, en °C.
const coolDayBelow = 18.0;

class SeasonStats {
  const SeasonStats({required this.meanTemp, required this.coolDays, required this.days});

  final double meanTemp;
  final int coolDays;

  /// Jours complets (au moins 12 relevés) pris en compte.
  final int days;
}

class SeasonComparison {
  const SeasonComparison({
    required this.current,
    required this.previous,
    required this.elapsedDays,
  });

  final SeasonStats current;
  final SeasonStats previous;

  /// Durée comparée : depuis le 1er octobre jusqu'à aujourd'hui (exclu).
  final int elapsedDays;

  /// Écart de température moyenne, saison en cours moins précédente.
  double get tempGap => current.meanTemp - previous.meanTemp;
}

SeasonStats? _stats(Map<DateTime, double> pMeans, DateTime pFrom, DateTime pTo) {
  final vDays = [
    for (final vEntry in pMeans.entries)
      if (!vEntry.key.isBefore(pFrom) && vEntry.key.isBefore(pTo)) vEntry.value,
  ];
  if (vDays.length < seasonCompareMinDays) {
    return null;
  }

  return SeasonStats(
    meanTemp: vDays.reduce((pA, pB) => pA + pB) / vDays.length,
    coolDays: vDays.where((pMean) => pMean < coolDayBelow).length,
    days: vDays.length,
  );
}

/// Saison en cours (depuis le 1er octobre, aujourd'hui exclu) face à la même période de la saison
/// d'avant. Null quand l'une des deux n'a pas assez de jours complets.
SeasonComparison? compareSeasons(List<Reading> pReadings, DateTime pNow) {
  final vToday = DateTime(pNow.year, pNow.month, pNow.day);
  final vStart = seasonStart(pNow);
  final vElapsed = vToday.difference(vStart).inDays;
  if (vElapsed < seasonCompareMinDays) {
    return null;
  }
  final vPrevStart = DateTime(vStart.year - 1, vStart.month, vStart.day);
  final vPrevEnd = vPrevStart.add(Duration(days: vElapsed));
  final vMeans = dailyMeanTemps(pReadings);
  final vCurrent = _stats(vMeans, vStart, vToday);
  final vPrevious = _stats(vMeans, vPrevStart, vPrevEnd);
  if (vCurrent == null || vPrevious == null) {
    return null;
  }

  return SeasonComparison(current: vCurrent, previous: vPrevious, elapsedDays: vElapsed);
}
