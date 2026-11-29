/// Comparaison de deux périodes choisies d'un capteur : moyennes, extrêmes et écart.
library;

import 'reading.dart';

/// Une période de jours entiers, du premier jour au dernier compris.
class DayRange {
  const DayRange(this.from, this.to);

  final DateTime from;
  final DateTime to;

  /// Début à minuit du premier jour, et fin au minuit qui suit le dernier.
  DateTime get start => DateTime(from.year, from.month, from.day);
  DateTime get end => DateTime(to.year, to.month, to.day + 1);

  int get days =>
      DateTime.utc(
        to.year,
        to.month,
        to.day,
      ).difference(DateTime.utc(from.year, from.month, from.day)).inDays +
      1;
}

class PeriodStats {
  const PeriodStats({
    required this.range,
    required this.count,
    required this.tempMean,
    required this.tempMin,
    required this.tempMax,
    required this.humidityMean,
  });

  final DayRange range;
  final int count;
  final double tempMean;
  final double tempMin;
  final double tempMax;
  final double humidityMean;
}

/// Statistiques des relevés d'une période ; null sous [pMinReadings] relevés, où une moyenne ne
/// dirait rien.
PeriodStats? periodStats(List<Reading> pReadings, DayRange pRange, {int pMinReadings = 12}) {
  final vIn = [
    for (final vReading in pReadings)
      if (!vReading.at.isBefore(pRange.start) && vReading.at.isBefore(pRange.end)) vReading,
  ];
  if (vIn.length < pMinReadings) {
    return null;
  }
  var vTemp = 0.0;
  var vHumidity = 0.0;
  var vMin = vIn.first.temp;
  var vMax = vIn.first.temp;
  for (final vReading in vIn) {
    vTemp += vReading.temp;
    vHumidity += vReading.humidity;
    if (vReading.temp < vMin) {
      vMin = vReading.temp;
    }
    if (vReading.temp > vMax) {
      vMax = vReading.temp;
    }
  }

  return PeriodStats(
    range: pRange,
    count: vIn.length,
    tempMean: vTemp / vIn.length,
    tempMin: vMin,
    tempMax: vMax,
    humidityMean: vHumidity / vIn.length,
  );
}

class PeriodComparison {
  const PeriodComparison({required this.a, required this.b});

  final PeriodStats a;
  final PeriodStats b;

  /// Écart de B par rapport à A, en °C et en points d'humidité.
  double get tempChange => b.tempMean - a.tempMean;
  double get humidityChange => b.humidityMean - a.humidityMean;
}

/// Compare deux périodes ; null quand l'une n'a pas assez de relevés.
PeriodComparison? comparePeriods(List<Reading> pReadings, DayRange pA, DayRange pB) {
  final vA = periodStats(pReadings, pA);
  final vB = periodStats(pReadings, pB);

  return vA == null || vB == null ? null : PeriodComparison(a: vA, b: vB);
}

/// Les sept derniers jours finis contre les sept d'avant (hier et les six jours d'avant, contre
/// les sept jours précédents).
(DayRange, DayRange) lastTwoWeeks(DateTime pNow) {
  final vToday = DateTime(pNow.year, pNow.month, pNow.day);

  return (
    DayRange(vToday.subtract(const Duration(days: 14)), vToday.subtract(const Duration(days: 8))),
    DayRange(vToday.subtract(const Duration(days: 7)), vToday.subtract(const Duration(days: 1))),
  );
}

/// Le mois fini le plus récent contre celui d'avant.
(DayRange, DayRange) lastTwoMonths(DateTime pNow) {
  DayRange month(int pYear, int pMonth) =>
      DayRange(DateTime(pYear, pMonth), DateTime(pYear, pMonth + 1, 0));
  final vPreviousMonth = DateTime(pNow.year, pNow.month - 1);
  final vBefore = DateTime(pNow.year, pNow.month - 2);

  return (month(vBefore.year, vBefore.month), month(vPreviousMonth.year, vPreviousMonth.month));
}
