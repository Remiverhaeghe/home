/// Dérive d'un capteur : l'écart avec un voisin de la même pièce qui change avec le temps.
library;

import 'house.dart';
import 'reading.dart';

/// Écart de température (°C) et d'humidité (points) qui, entre l'ancienne période et la récente,
/// fait soupçonner un capteur.
const driftTempChange = 1.0;
const driftHumidityChange = 8.0;

/// Nombre de paires de relevés exigé dans chaque période pour juger.
const driftMinPairs = 12;

/// Deux relevés sont une paire s'ils sont séparés de moins de ce délai.
const _pairWindow = Duration(minutes: 10);

/// Un capteur dont l'écart avec un voisin de sa pièce a bougé de [change] entre la période d'avant
/// et la récente ; [change] est négatif quand [sensorName] mesure de moins en moins que le voisin.
class SensorDrift {
  const SensorDrift({
    required this.sensorName,
    required this.otherName,
    required this.change,
    required this.humidity,
  });

  final String sensorName;
  final String otherName;
  final double change;

  /// Vrai quand la dérive porte sur l'humidité, faux pour la température.
  final bool humidity;
}

/// Écart moyen de [pA] moins [pB] sur les paires de relevés entre [pFrom] (inclus) et [pTo]
/// (exclu) ; null s'il y a moins de [driftMinPairs] paires.
double? meanGap(
  List<Reading> pA,
  List<Reading> pB,
  DateTime pFrom,
  DateTime pTo, {
  required bool pHumidity,
}) {
  var vSum = 0.0;
  var vCount = 0;
  var vNext = 0;
  for (final vReading in pA) {
    if (vReading.at.isBefore(pFrom) || !vReading.at.isBefore(pTo)) {
      continue;
    }
    // Les relevés sont triés : [vNext] est le premier relevé de [pB] après celui-ci, sans reprendre
    // la liste du début à chaque fois
    while (vNext < pB.length && !pB[vNext].at.isAfter(vReading.at)) {
      vNext++;
    }
    Reading? vNearest;
    for (final vIndex in [vNext - 1, vNext]) {
      if (vIndex < 0 || vIndex >= pB.length) {
        continue;
      }
      final vGap = pB[vIndex].at.difference(vReading.at).abs();
      if (vNearest == null || vGap < vNearest.at.difference(vReading.at).abs()) {
        vNearest = pB[vIndex];
      }
    }
    if (vNearest == null || vNearest.at.difference(vReading.at).abs() > _pairWindow) {
      continue;
    }
    vSum += pHumidity ? vReading.humidity - vNearest.humidity : vReading.temp - vNearest.temp;
    vCount++;
  }

  return vCount < driftMinPairs ? null : vSum / vCount;
}

/// Dérives à l'instant [pNow] : pour chaque pièce ayant au moins deux capteurs ([pRooms] range le
/// nom du capteur dans sa pièce ; un capteur absent ou dehors n'y est pas), l'écart de chaque capteur
/// avec le premier de la pièce (par ordre de nom) est mesuré sur les 3 derniers jours puis sur les
/// 4 jours d'avant. Une dérive est signalée quand l'écart a bougé de [driftTempChange] °C ou
/// [driftHumidityChange] points. Si c'est le premier qui dérive, tous les autres sont signalés
/// contre lui : le message nomme le voisin pour que l'on sache lequel vérifier.
List<SensorDrift> sensorDrifts(
  List<Sensor> pSensors,
  Map<String, String> pRooms,
  DateTime pNow,
) {
  final vRecentFrom = pNow.subtract(const Duration(days: 3));
  final vEarlyFrom = pNow.subtract(const Duration(days: 7));
  final rDrifts = <SensorDrift>[];
  final vByRoom = <String, List<Sensor>>{};
  for (final vSensor in pSensors) {
    final vRoom = pRooms[vSensor.name];
    if (vRoom != null && vSensor.readings.isNotEmpty) {
      vByRoom.putIfAbsent(vRoom, () => []).add(vSensor);
    }
  }
  for (final vGroup in vByRoom.values) {
    if (vGroup.length < 2) {
      continue;
    }
    vGroup.sort((pA, pB) => pA.name.compareTo(pB.name));
    final vFirst = vGroup.first;
    for (final vOther in vGroup.skip(1)) {
      for (final vHumidity in const [false, true]) {
        final vEarly = meanGap(
          vOther.readings,
          vFirst.readings,
          vEarlyFrom,
          vRecentFrom,
          pHumidity: vHumidity,
        );
        final vRecent = meanGap(
          vOther.readings,
          vFirst.readings,
          vRecentFrom,
          pNow.add(const Duration(minutes: 1)),
          pHumidity: vHumidity,
        );
        if (vEarly == null || vRecent == null) {
          continue;
        }
        final vChange = vRecent - vEarly;
        if (vChange.abs() >= (vHumidity ? driftHumidityChange : driftTempChange)) {
          rDrifts.add(
            SensorDrift(
              sensorName: vOther.name,
              otherName: vFirst.name,
              change: vChange,
              humidity: vHumidity,
            ),
          );
        }
      }
    }
  }

  return rDrifts;
}

/// Pièce de chaque capteur rangé dedans ; les capteurs de dehors et ceux sans pièce sont laissés.
Map<String, String> sensorRooms(House pHouse) => {
  for (final vEntry in pHouse.places.entries)
    if (!vEntry.value.outdoor && vEntry.value.room.trim().isNotEmpty)
      vEntry.key: vEntry.value.room.trim().toLowerCase(),
};

