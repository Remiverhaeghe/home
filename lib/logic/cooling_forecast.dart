/// Simulation d'un arrêt du chauffage : en combien de temps une pièce passerait sous une
/// température, d'après la vitesse à laquelle elle s'est refroidie quand on l'a mesurée.
library;

import 'insights.dart';
import 'reading.dart';

/// Au-delà, la projection n'a plus de sens : la météo aura changé dix fois.
const coolingForecastMaxHours = 48.0;

/// Dernier relevé trop ancien pour partir de lui.
const coolingForecastFresh = Duration(minutes: 90);

/// Jours de relevés regardés pour mesurer la vitesse de refroidissement.
const coolingForecastDays = 30;

class CoolingForecast {
  const CoolingForecast({
    required this.threshold,
    required this.startTemp,
    required this.hours,
    required this.minutesPerDegree,
  });

  /// Température visée, en °C.
  final double threshold;

  /// Température de départ : le dernier relevé.
  final double startTemp;

  /// Heures avant d'atteindre la cible ; 0 quand la pièce est déjà dessous.
  final double hours;

  /// Vitesse mesurée : minutes pour perdre un degré.
  final int minutesPerDegree;

  bool get alreadyBelow => startTemp <= threshold;

  /// Vrai quand la durée dépasse [coolingForecastMaxHours] : on dit « plus de deux jours ».
  bool get tooLong => hours > coolingForecastMaxHours;
}

/// Projection d'un arrêt du chauffage à l'instant [pNow], vers [pThreshold] °C. Null quand le dernier
/// relevé date de plus de [coolingForecastFresh] (la pièce a pu changer depuis), ou quand la pièce n'a
/// jamais été mesurée en train de se refroidir : Home ne devine pas une vitesse.
CoolingForecast? coolingForecast(List<Reading> pReadings, double pThreshold, DateTime pNow) {
  if (pReadings.isEmpty) {
    return null;
  }
  final vLast = pReadings.last;
  if (pNow.difference(vLast.at) > coolingForecastFresh) {
    return null;
  }
  final vFrom = pNow.subtract(const Duration(days: coolingForecastDays));
  final vRecent = [
    for (final vReading in pReadings)
      if (!vReading.at.isBefore(vFrom)) vReading,
  ];
  final vRate = coolingRate(vRecent);
  if (vRate == null || vRate <= 0) {
    return null;
  }
  final vHours = vLast.temp <= pThreshold ? 0.0 : (vLast.temp - pThreshold) / vRate;

  return CoolingForecast(
    threshold: pThreshold,
    startTemp: vLast.temp,
    hours: vHours,
    minutesPerDegree: (60 / vRate).round(),
  );
}
