/// Températures d'une même pièce à des positions différentes : capteurs et sondes (poêle, clims)
/// rangés dans la même pièce. L'écart entre le point le plus froid et le plus chaud dit si l'air
/// se stratifie ou si une source de chaleur fausse la mesure.
library;

import 'house.dart';
import 'probes.dart';
import 'reading.dart';

/// Une mesure ne compte que si elle a moins de deux heures.
const spotMaxAge = Duration(hours: 2);

class SpotTemp {
  const SpotTemp({required this.source, required this.temp, required this.at, this.spot});

  /// Nom du capteur ou de la sonde.
  final String source;
  final double temp;
  final DateTime at;
  final SensorSpot? spot;
}

class RoomSpots {
  const RoomSpots({required this.room, required this.temps});

  final String room;

  /// Du plus froid au plus chaud.
  final List<SpotTemp> temps;

  SpotTemp get coldest => temps.first;
  SpotTemp get warmest => temps.last;
  double get spread => warmest.temp - coldest.temp;
}

/// Pièces où au moins deux mesures récentes existent, celle au plus grand écart d'abord.
/// [pProbeNames] donne le nom affiché de chaque sonde, par identifiant.
List<RoomSpots> roomSpots({
  required List<Sensor> pSensors,
  required ProbeLog pProbes,
  required Map<String, String> pProbeNames,
  required House pHouse,
  required DateTime pNow,
}) {
  final vByRoom = <String, List<SpotTemp>>{};
  void add(String pId, String pSource, DateTime? pAt, double? pTemp) {
    final vPlace = pHouse.placeOf(pId);
    final vRoom = vPlace.room.trim();
    if (vPlace.outdoor || vRoom.isEmpty || pAt == null || pTemp == null) {
      return;
    }
    if (pNow.difference(pAt) > spotMaxAge) {
      return;
    }
    vByRoom
        .putIfAbsent(vRoom, () => [])
        .add(SpotTemp(source: pSource, temp: pTemp, at: pAt, spot: vPlace.spot));
  }

  for (final vSensor in pSensors) {
    add(vSensor.name, vSensor.title, vSensor.last?.at, vSensor.last?.temp);
  }
  for (final vEntry in pProbeNames.entries) {
    final vLast = pProbes.lastOf(vEntry.key);
    add(vEntry.key, vEntry.value, vLast?.at, vLast?.temp);
  }

  return [
    for (final vEntry in vByRoom.entries)
      if (vEntry.value.length >= 2)
        RoomSpots(
          room: vEntry.key,
          temps: [...vEntry.value]..sort((pA, pB) => pA.temp.compareTo(pB.temp)),
        ),
  ]..sort((pA, pB) => pB.spread.compareTo(pA.spread));
}
