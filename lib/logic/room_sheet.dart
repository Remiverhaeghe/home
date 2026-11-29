/// Fiche d'une pièce : ce qu'elle mesure en ce moment, sur la semaine, et les notes qui la concernent.
library;

import 'house.dart';
import 'notes.dart';
import 'reading.dart';

/// Vrai quand le capteur est rangé dans la pièce [pRoom] (casse et espaces ignorés), dehors exclu.
bool inRoom(SensorPlace pPlace, String pRoom) =>
    !pPlace.outdoor && pPlace.room.trim().toLowerCase() == pRoom.trim().toLowerCase();

class RoomSheet {
  const RoomSheet({
    required this.room,
    required this.sensors,
    required this.notes,
    required this.days,
    required this.readingCount,
    this.floor,
    this.area,
    this.ceiling,
    this.temp,
    this.humidity,
    this.tempMin,
    this.tempMax,
    this.tempMean,
  });

  final String room;
  final int? floor;

  /// Identifiants des capteurs rangés dans la pièce.
  final List<String> sensors;

  /// Surface en m² et hauteur sous plafond en m, quand un des capteurs de la pièce les donne.
  final double? area;
  final double? ceiling;

  /// Moyenne des derniers relevés des capteurs de la pièce.
  final double? temp;
  final double? humidity;

  /// Extrêmes et moyenne sur [days] jours, null sans relevé sur la période.
  final double? tempMin;
  final double? tempMax;
  final double? tempMean;
  final int days;
  final int readingCount;

  /// Notes de la pièce, de la plus récente à la plus ancienne.
  final List<HouseNote> notes;

  double? get volume => area == null || ceiling == null ? null : area! * ceiling!;
}

/// Fiche de la pièce [pRoom] ; null quand aucun capteur n'y est rangé.
RoomSheet? roomSheet(
  String pRoom,
  List<Sensor> pSensors,
  House pHouse,
  List<HouseNote> pNotes,
  DateTime pNow, {
  int pDays = 7,
}) {
  final vInRoom = [
    for (final vSensor in pSensors)
      if (inRoom(pHouse.placeOf(vSensor.name), pRoom)) vSensor,
  ];
  if (vInRoom.isEmpty) {
    return null;
  }
  final vPlaces = [for (final vSensor in vInRoom) pHouse.placeOf(vSensor.name)];
  final vFloors = {for (final vPlace in vPlaces) ?vPlace.floor};
  final vSince = pNow.subtract(Duration(days: pDays));
  final vReadings = [
    for (final vSensor in vInRoom)
      for (final vReading in vSensor.readings)
        if (!vReading.at.isBefore(vSince) && !vReading.at.isAfter(pNow)) vReading,
  ];
  final vLasts = [
    for (final vSensor in vInRoom)
      if (vSensor.last != null) vSensor.last!,
  ];
  double mean(Iterable<double> pValues) => pValues.reduce((pA, pB) => pA + pB) / pValues.length;
  final vNames = {for (final vSensor in vInRoom) vSensor.name};
  final vNotes = [
    for (final vNote in pNotes)
      if ((vNote.room != null && vNote.room!.trim().toLowerCase() == pRoom.trim().toLowerCase()) ||
          (vNote.sensor != null && vNames.contains(vNote.sensor)))
        vNote,
  ];

  return RoomSheet(
    room: pHouse.placeOf(vInRoom.first.name).room.trim(),
    floor: vFloors.length == 1 ? vFloors.first : null,
    sensors: [for (final vSensor in vInRoom) vSensor.name],
    area: vPlaces.map((pPlace) => pPlace.area).nonNulls.firstOrNull,
    ceiling: vPlaces.map((pPlace) => pPlace.ceiling).nonNulls.firstOrNull,
    temp: vLasts.isEmpty ? null : mean(vLasts.map((pR) => pR.temp)),
    humidity: vLasts.isEmpty ? null : mean(vLasts.map((pR) => pR.humidity)),
    tempMin: vReadings.isEmpty ? null : vReadings.map((pR) => pR.temp).reduce(_min),
    tempMax: vReadings.isEmpty ? null : vReadings.map((pR) => pR.temp).reduce(_max),
    tempMean: vReadings.isEmpty ? null : mean(vReadings.map((pR) => pR.temp)),
    days: pDays,
    readingCount: vReadings.length,
    notes: vNotes,
  );
}

double _min(double pA, double pB) => pB < pA ? pB : pA;

double _max(double pA, double pB) => pB > pA ? pB : pA;
