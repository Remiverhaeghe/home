import 'reading.dart';
import 'rooms.dart';

/// Nombre d'heures que la mini-courbe du widget d'une pièce couvre.
const roomCurveHours = 24;

/// Il faut au moins ce nombre de points pour tracer une ligne.
const roomCurveMinPoints = 3;

/// Température moyenne de la pièce heure par heure sur les dernières 24 h, la plus ancienne
/// d'abord. Les capteurs de la pièce sont moyennés ensemble ; une heure sans relevé est sautée,
/// et sous [roomCurveMinPoints] points la liste est vide (le widget n'affiche alors pas de courbe).
List<double> roomCurve(List<Sensor> pSensors, RoomStatus pRoom, DateTime pNow) {
  final vSince = pNow.subtract(const Duration(hours: roomCurveHours));
  final vBuckets = List.generate(roomCurveHours, (_) => <double>[]);
  for (final vSensor in pSensors) {
    if (!pRoom.sensors.contains(vSensor.name)) {
      continue;
    }
    for (final vReading in vSensor.readings) {
      if (vReading.at.isBefore(vSince) || vReading.at.isAfter(pNow)) {
        continue;
      }
      final vAgo = pNow.difference(vReading.at).inMinutes ~/ 60;
      vBuckets[roomCurveHours - 1 - vAgo.clamp(0, roomCurveHours - 1)].add(vReading.temp);
    }
  }
  final rCurve = [
    for (final vValues in vBuckets)
      if (vValues.isNotEmpty) vValues.reduce((pA, pB) => pA + pB) / vValues.length,
  ];

  return rCurve.length < roomCurveMinPoints ? [] : rCurve;
}
