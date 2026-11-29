/// Pièces calmes : des journées où la température et l'humidité bougent à peine. Sans capteur de
/// présence, c'est un indice et non une preuve : une pièce vide, une porte fermée, mais aussi une
/// pièce bien régulée donnent la même courbe plate.
library;

import 'house.dart';
import 'reading.dart';
import 'room_sheet.dart';

/// Une journée ne compte qu'avec au moins ce nombre de relevés.
const quietMinReadingsPerDay = 6;

/// Amplitude moyenne par jour en dessous de laquelle une pièce est dite calme.
const quietTempSwingMax = 1.0;
const quietHumiditySwingMax = 6.0;

class QuietRoom {
  const QuietRoom({
    required this.room,
    required this.tempSwing,
    required this.humiditySwing,
    required this.days,
  });

  final String room;

  /// Amplitude moyenne par jour, en °C et en points d'humidité.
  final double tempSwing;
  final double humiditySwing;

  /// Journées complètes qui ont servi au calcul.
  final int days;
}

/// Pièces calmes sur les [pDays] derniers jours, par ordre alphabétique. Il faut au moins
/// [pMinDays] journées avec assez de relevés ; en dessous, la pièce n'est pas jugée.
List<QuietRoom> quietRooms(
  List<Sensor> pSensors,
  House pHouse,
  DateTime pNow, {
  int pDays = 7,
  int pMinDays = 4,
}) {
  final vRooms = <String, String>{};
  for (final vSensor in pSensors) {
    final vPlace = pHouse.placeOf(vSensor.name);
    if (!vPlace.outdoor && vPlace.room.trim().isNotEmpty) {
      vRooms.putIfAbsent(vPlace.room.trim().toLowerCase(), () => vPlace.room.trim());
    }
  }
  final vSince = DateTime(pNow.year, pNow.month, pNow.day).subtract(Duration(days: pDays));
  final rQuiet = <QuietRoom>[];
  for (final vEntry in vRooms.entries) {
    final vByDay = <DateTime, List<Reading>>{};
    for (final vSensor in pSensors) {
      if (!inRoom(pHouse.placeOf(vSensor.name), vEntry.value)) {
        continue;
      }
      for (final vReading in vSensor.readings) {
        if (vReading.at.isBefore(vSince) || vReading.at.isAfter(pNow)) {
          continue;
        }
        final vDay = DateTime(vReading.at.year, vReading.at.month, vReading.at.day);
        vByDay.putIfAbsent(vDay, () => []).add(vReading);
      }
    }
    final vFull = [
      for (final vList in vByDay.values)
        if (vList.length >= quietMinReadingsPerDay) vList,
    ];
    if (vFull.length < pMinDays) {
      continue;
    }
    double swing(List<Reading> pList, double Function(Reading) pValue) {
      final vValues = pList.map(pValue);

      return vValues.reduce((pA, pB) => pB > pA ? pB : pA) -
          vValues.reduce((pA, pB) => pB < pA ? pB : pA);
    }

    final vTemp = vFull.map((pList) => swing(pList, (pR) => pR.temp)).reduce((pA, pB) => pA + pB);
    final vHumidity = vFull
        .map((pList) => swing(pList, (pR) => pR.humidity))
        .reduce((pA, pB) => pA + pB);
    final vTempMean = vTemp / vFull.length;
    final vHumidityMean = vHumidity / vFull.length;
    if (vTempMean < quietTempSwingMax && vHumidityMean < quietHumiditySwingMax) {
      rQuiet.add(
        QuietRoom(
          room: vEntry.value,
          tempSwing: vTempMean,
          humiditySwing: vHumidityMean,
          days: vFull.length,
        ),
      );
    }
  }
  rQuiet.sort((pA, pB) => pA.room.toLowerCase().compareTo(pB.room.toLowerCase()));

  return rQuiet;
}
