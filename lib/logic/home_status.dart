/// Bandeau d'état de l'accueil et pièces froides : ce qu'il faut savoir d'un coup d'œil, calculé sur
/// les derniers relevés, les alertes en cours et les réglages lus des appareils.
library;

import 'dart:math' show max, min;

import 'alerts.dart';
import 'house.dart';
import 'house_trend.dart';
import 'insights.dart';
import 'reading.dart';
import 'rooms.dart';
import 'sensor_drift.dart';
import 'why_cold.dart';

/// État de la maison à un instant : alertes en cours, clims allumées, poêle, tendance de la semaine.
class HomeStatus {
  const HomeStatus({
    required this.alerts,
    required this.climsOn,
    required this.stoveOn,
    required this.trend,
    this.lowest,
    this.highest,
    this.mean,
  });

  final int alerts;
  final int climsOn;

  /// Null sans poêle ou sans lecture.
  final bool? stoveOn;

  /// Semaine passée, null sans relevé d'intérieur.
  final PeriodChange? trend;

  /// Pièce la plus fraîche, la plus chaude et moyenne des pièces, en °C ; null sans relevé.
  final double? lowest;
  final double? highest;
  final double? mean;

  /// Vrai quand rien n'est à dire : le bandeau se tait.
  bool get isEmpty => alerts == 0 && climsOn == 0 && stoveOn != true && trend == null;
}

/// État de la maison à [pNow]. [pClimsOn] est le nombre de clims allumées d'après leur dernière
/// lecture, [pStoveOn] l'état du poêle quand il est connu.
HomeStatus homeStatus({
  required List<Sensor> pSensors,
  required House pHouse,
  required DateTime pNow,
  int pClimsOn = 0,
  bool? pStoveOn,
}) {
  final vAlerts = evaluateAlerts(
    pSensors,
    pNow,
    pOutdoor: {
      for (final vSensor in pSensors)
        if (pHouse.placeOf(vSensor.name).outdoor) vSensor.name,
    },
    pRooms: sensorRooms(pHouse),
  );

  final vTemps = [for (final vRoom in roomStatuses(pSensors, pHouse)) vRoom.temp];

  return HomeStatus(
    alerts: vAlerts.length,
    climsOn: pClimsOn,
    stoveOn: pStoveOn,
    trend: houseWeekTrend(pSensors, pHouse, pNow),
    lowest: vTemps.isEmpty ? null : vTemps.reduce(min),
    highest: vTemps.isEmpty ? null : vTemps.reduce(max),
    mean: vTemps.isEmpty ? null : vTemps.reduce((pA, pB) => pA + pB) / vTemps.length,
  );
}

/// Une pièce sous le seuil de froid, avec ce que les relevés disent sur la cause.
class ColdRoom {
  const ColdRoom({required this.room, required this.temp, required this.causes});

  final String room;
  final double temp;

  /// Vide quand les relevés n'expliquent rien.
  final List<ColdFinding> causes;
}

/// Pièces plus fraîches que [pColdBelow] à [pNow], les plus froides d'abord. Les causes sont celles
/// de [whyCold] sur le capteur de la pièce au relevé le plus récent.
List<ColdRoom> coldRooms({
  required List<Sensor> pSensors,
  required House pHouse,
  required DateTime pNow,
  List<Reading> pOutdoor = const [],
  double pColdBelow = coldBelow,
}) {
  final rCold = <ColdRoom>[];
  for (final vRoom in roomStatuses(pSensors, pHouse)) {
    if (vRoom.temp >= pColdBelow) {
      continue;
    }
    final vReadings =
        [
            for (final vSensor in pSensors)
              if (vRoom.sensors.contains(vSensor.name) && vSensor.last != null) vSensor,
          ].map((pSensor) => pSensor.readings).toList()
          ..sort((pA, pB) => pB.last.at.compareTo(pA.last.at));
    rCold.add(
      ColdRoom(
        room: vRoom.room,
        temp: vRoom.temp,
        causes: vReadings.isEmpty
            ? const []
            : whyCold(
                pReadings: vReadings.first,
                pNow: pNow,
                pOutdoor: pOutdoor,
                pColdBelow: pColdBelow,
              ),
      ),
    );
  }
  rCold.sort((pA, pB) => pA.temp.compareTo(pB.temp));

  return rCold;
}
