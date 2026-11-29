/// Où en est le soleil dans sa journée, pour le schéma de l'accueil.
library;

import 'sun_times.dart';

/// Avancement du soleil entre son lever (0) et son coucher (1) ; null avant le lever et après le
/// coucher.
double? sunProgress(SunTimes pTimes, DateTime pNow) {
  if (pNow.isBefore(pTimes.sunrise) || pNow.isAfter(pTimes.sunset)) {
    return null;
  }
  final vTotal = pTimes.sunset.difference(pTimes.sunrise).inSeconds;
  if (vTotal <= 0) {
    return null;
  }

  return pNow.difference(pTimes.sunrise).inSeconds / vTotal;
}

/// Durée du jour, du lever au coucher.
Duration dayLength(SunTimes pTimes) => pTimes.sunset.difference(pTimes.sunrise);
