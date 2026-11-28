/// Santé de l'air par pièce : temps passé dans l'air humide (risque de moisissure) et évolution du
/// confort d'une semaine à l'autre. Des repères tirés des relevés, pas des mesures de moisissure.
library;

import 'alerts.dart' show humidityAlertLevel;
import 'analysis.dart';
import 'house.dart';
import 'reading.dart';

/// Au-delà de ce nombre d'heures au-dessus du seuil d'humidité sur 7 jours, le risque est signalé.
const moldRiskHours = 24.0;

/// Relevés minimum (en heures couvertes) pour comparer deux semaines.
const trendMinHours = 12.0;

String _roomName(House pHouse, Sensor pSensor) {
  final vRoom = pHouse.placeOf(pSensor.name).room.trim();

  return vRoom.isEmpty ? pSensor.title : vRoom;
}

Iterable<Sensor> _indoor(List<Sensor> pSensors, House pHouse) =>
    pSensors.where((pSensor) => !pHouse.placeOf(pSensor.name).outdoor);

List<Reading> _between(List<Reading> pReadings, DateTime pFrom, DateTime pTo) => [
  for (final vReading in pReadings)
    if (vReading.at.isAfter(pFrom) && !vReading.at.isAfter(pTo)) vReading,
];

/// Heures passées à [pLevel] % d'humidité ou plus, sur les 7 derniers jours, pour une pièce.
class MoldRoom {
  const MoldRoom({required this.name, required this.hours});

  final String name;
  final double hours;

  bool get risk => hours >= moldRiskHours;
}

/// Les pièces qui ont passé au moins une heure dans l'air humide, de la plus exposée à la moins.
List<MoldRoom> moldRooms(
  List<Sensor> pSensors,
  House pHouse,
  DateTime pNow, {
  double pLevel = humidityAlertLevel,
}) {
  final vFrom = pNow.subtract(const Duration(days: 7));

  return [
    for (final vSensor in _indoor(pSensors, pHouse))
      // La plage « confort » est ici réduite à l'humidité : toute température, humidité au seuil
      // ou au-dessus
      if (comfortHours(
            _between(vSensor.readings, vFrom, pNow),
            pTempMin: -100,
            pTempMax: 100,
            pHumidityMin: pLevel,
            pHumidityMax: 100,
          ).comfortHours
          case final double vHours when vHours >= 1)
        MoldRoom(name: _roomName(pHouse, vSensor), hours: vHours),
  ]..sort((pA, pB) => pB.hours.compareTo(pA.hours));
}

/// Part du temps en confort cette semaine et la semaine d'avant, pour une pièce.
class ComfortTrend {
  const ComfortTrend({required this.name, required this.thisWeek, required this.lastWeek});

  final String name;
  final double thisWeek;
  final double lastWeek;

  /// Écart en points de pourcentage (positif : mieux que la semaine d'avant).
  int get points => ((thisWeek - lastWeek) * 100).round();
}

/// Évolution du confort par pièce ; les pièces sans assez de relevés sur l'une des deux semaines
/// sont écartées. Rangées de celle qui progresse le plus à celle qui recule le plus.
List<ComfortTrend> comfortTrends(List<Sensor> pSensors, House pHouse, DateTime pNow) {
  final vWeek = pNow.subtract(const Duration(days: 7));
  final vTwoWeeks = pNow.subtract(const Duration(days: 14));

  return [
    for (final vSensor in _indoor(pSensors, pHouse))
      if (comfortHours(_between(vSensor.readings, vWeek, pNow)) case final ComfortShare vNow
          when vNow.totalHours >= trendMinHours)
        if (comfortHours(_between(vSensor.readings, vTwoWeeks, vWeek)) case final ComfortShare vBefore
            when vBefore.totalHours >= trendMinHours)
          ComfortTrend(
            name: _roomName(pHouse, vSensor),
            thisWeek: vNow.share,
            lastWeek: vBefore.share,
          ),
  ]..sort((pA, pB) => pB.points.compareTo(pA.points));
}
