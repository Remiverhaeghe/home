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

  /// Moyenne de la pièce sans les mesures prises près d'une source de chaleur, qui la fausseraient ;
  /// null si toutes y sont.
  double? get mean {
    final vTemps = [
      for (final vTemp in temps)
        if (vTemp.spot != SensorSpot.heat) vTemp.temp,
    ];

    return vTemps.isEmpty ? null : vTemps.reduce((pA, pB) => pA + pB) / vTemps.length;
  }

  /// Mesures qui s'écartent d'au moins [misplacedSpread] des autres : une mesure trop chaude hors
  /// source de chaleur, ou trop froide hors du bas de la pièce, est peut-être mal placée.
  List<MisplacedHint> get misplaced {
    if (temps.length < 3 || spread < misplacedSpread) {
      return const [];
    }

    return [
      if (warmest.spot != SensorSpot.heat) MisplacedHint(warmest.source, true),
      if (coldest.spot != SensorSpot.floor) MisplacedHint(coldest.source, false),
    ];
  }
}

/// Écart à partir duquel une mesure isolée fait douter de son emplacement, en °C. Un repère, pas
/// une norme.
const misplacedSpread = 3.0;

class MisplacedHint {
  const MisplacedHint(this.source, this.tooWarm);

  final String source;

  /// Vrai : plus chaude que les autres (source de chaleur proche) ; faux : plus froide (fenêtre,
  /// courant d'air).
  final bool tooWarm;
}

/// Écart moyen entre le haut et le bas d'une pièce sur 24 h.
class Stratification {
  const Stratification({required this.room, required this.floor, required this.high});

  final String room;
  final double floor;
  final double high;
  double get delta => high - floor;

  /// À partir de cet écart, brasser l'air ou baisser la température du haut a un sens, en °C.
  static const adviceDelta = 2.0;
  bool get advice => delta >= adviceDelta;
}

/// Pièces ayant au moins une mesure au sol et une en hauteur sur les dernières 24 h.
List<Stratification> stratifications({
  required List<Sensor> pSensors,
  required ProbeLog pProbes,
  required Map<String, String> pProbeNames,
  required House pHouse,
  required DateTime pNow,
}) {
  final vFrom = pNow.subtract(const Duration(hours: 24));
  final vFloor = <String, List<double>>{};
  final vHigh = <String, List<double>>{};
  void add(String pId, Iterable<({DateTime at, double temp})> pReadings) {
    final vPlace = pHouse.placeOf(pId);
    final vRoom = vPlace.room.trim();
    final vTarget = switch (vPlace.spot) {
      SensorSpot.floor => vFloor,
      SensorSpot.high => vHigh,
      _ => null,
    };
    if (vPlace.outdoor || vRoom.isEmpty || vTarget == null) {
      return;
    }
    for (final vReading in pReadings) {
      if (vReading.at.isAfter(vFrom)) {
        vTarget.putIfAbsent(vRoom, () => []).add(vReading.temp + (vPlace.offset ?? 0));
      }
    }
  }

  for (final vSensor in pSensors) {
    add(vSensor.name, [for (final vR in vSensor.readings) (at: vR.at, temp: vR.temp)]);
  }
  for (final vId in pProbeNames.keys) {
    add(vId, [for (final vR in pProbes.of(vId)) (at: vR.at, temp: vR.temp)]);
  }
  double mean(List<double> pValues) => pValues.reduce((pA, pB) => pA + pB) / pValues.length;

  return [
    for (final vRoom in vFloor.keys)
      if (vHigh.containsKey(vRoom))
        Stratification(room: vRoom, floor: mean(vFloor[vRoom]!), high: mean(vHigh[vRoom]!)),
  ]..sort((pA, pB) => pB.delta.compareTo(pA.delta));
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
        .add(
          SpotTemp(source: pSource, temp: pTemp + (vPlace.offset ?? 0), at: pAt, spot: vPlace.spot),
        );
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
