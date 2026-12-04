/// Tendance de la maison sur la semaine : température moyenne des capteurs d'intérieur sur les
/// 7 derniers jours, et écart avec les 7 jours d'avant.
library;

import 'house.dart';
import 'insights.dart';
import 'reading.dart';

/// Moyenne de la semaine et écart avec la semaine d'avant, ou null quand aucun capteur d'intérieur
/// n'a de relevé sur la semaine. L'écart est null sans relevé la semaine d'avant. Le dehors n'entre
/// pas dans la moyenne.
PeriodChange? houseWeekTrend(List<Sensor> pSensors, House pHouse, DateTime pNow) {
  final vReadings = [
    for (final vSensor in pSensors)
      if (!pHouse.placeOf(vSensor.name).outdoor) ...vSensor.readings,
  ];
  final vWeek = periodChanges(vReadings, pNow).first;

  return vWeek.temp == null ? null : vWeek;
}
