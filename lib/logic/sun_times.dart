/// Lever et coucher du soleil d'un lieu, par la formule simplifiée de la NOAA (précision de
/// quelques minutes, suffisante pour changer de thème). Pas de réseau : seules les coordonnées de la
/// maison servent.
library;

import 'dart:math' as math;

class SunTimes {
  const SunTimes({required this.sunrise, required this.sunset});

  final DateTime sunrise;
  final DateTime sunset;
}

double _rad(double pDegrees) => pDegrees * math.pi / 180;

/// Lever et coucher du jour calendaire [pDay] à la latitude et longitude données, en heure locale ;
/// null quand le soleil ne se lève pas ou ne se couche pas ce jour-là (régions polaires).
SunTimes? sunTimes(double pLatitude, double pLongitude, DateTime pDay) {
  final vDayOfYear = DateTime.utc(pDay.year, pDay.month, pDay.day)
          .difference(DateTime.utc(pDay.year))
          .inDays +
      1;
  final vGamma = 2 * math.pi / 365 * (vDayOfYear - 1);
  final vEquation =
      229.18 *
      (0.000075 +
          0.001868 * math.cos(vGamma) -
          0.032077 * math.sin(vGamma) -
          0.014615 * math.cos(2 * vGamma) -
          0.040849 * math.sin(2 * vGamma));
  final vDeclination =
      0.006918 -
      0.399912 * math.cos(vGamma) +
      0.070257 * math.sin(vGamma) -
      0.006758 * math.cos(2 * vGamma) +
      0.000907 * math.sin(2 * vGamma) -
      0.002697 * math.cos(3 * vGamma) +
      0.00148 * math.sin(3 * vGamma);
  final vCosHour =
      math.cos(_rad(90.833)) / (math.cos(_rad(pLatitude)) * math.cos(vDeclination)) -
      math.tan(_rad(pLatitude)) * math.tan(vDeclination);
  if (vCosHour < -1 || vCosHour > 1) {
    return null;
  }
  final vHourAngle = math.acos(vCosHour) * 180 / math.pi;
  final vMidnight = DateTime.utc(pDay.year, pDay.month, pDay.day);
  DateTime at(double pMinutes) =>
      vMidnight.add(Duration(seconds: (pMinutes * 60).round())).toLocal();

  return SunTimes(
    sunrise: at(720 - 4 * (pLongitude + vHourAngle) - vEquation),
    sunset: at(720 - 4 * (pLongitude - vHourAngle) - vEquation),
  );
}
