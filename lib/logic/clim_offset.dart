/// Écart d'une clim avec les capteurs de sa pièce : sa sonde mesure-t-elle plus chaud ou plus froid
/// que l'air de la pièce ? Une clim lit près de sa bouche de soufflage, d'où un biais courant ;
/// le connaître évite de croire que la pièce est plus chaude ou plus froide qu'elle n'est.
library;

import 'house.dart';
import 'probes.dart';
import 'reading.dart';
import 'sensor_drift.dart' show driftMinPairs, meanGap;

/// Écart moyen de la sonde d'une clim moins les capteurs de sa pièce.
class ClimOffset {
  const ClimOffset({
    required this.probeId,
    required this.name,
    required this.room,
    required this.gap,
  });

  final String probeId;
  final String name;
  final String room;

  /// Écart moyen en °C : positif quand la clim lit plus chaud que les capteurs de la pièce.
  final double gap;
}

/// Écart en dessous duquel on ne signale rien, en °C : sous le dixième de degré, c'est du bruit.
const climOffsetMin = 0.5;

/// Pour chaque sonde de [pProbeNames] rangée dans une pièce qui a des capteurs (hors source de
/// chaleur), l'écart moyen sur [pDays] jours avec la moyenne de ces capteurs. Sans [driftMinPairs]
/// paires de relevés proches, la clim est ignorée. Du plus grand écart au plus petit.
List<ClimOffset> climOffsets({
  required List<Sensor> pSensors,
  required ProbeLog pProbes,
  required Map<String, String> pProbeNames,
  required House pHouse,
  required DateTime pNow,
  int pDays = 7,
}) {
  final vFrom = pNow.subtract(Duration(days: pDays));
  final vTo = pNow.add(const Duration(minutes: 1));
  final rOffsets = <ClimOffset>[];
  for (final vEntry in pProbeNames.entries) {
    final vPlace = pHouse.placeOf(vEntry.key);
    final vRoom = vPlace.room.trim();
    if (vRoom.isEmpty || vPlace.outdoor) {
      continue;
    }
    final vProbe = [
      for (final vReading in pProbes.of(vEntry.key))
        Reading(at: vReading.at, temp: vReading.temp + (vPlace.offset ?? 0), humidity: 0),
    ];
    final vGaps = <double>[];
    for (final vSensor in pSensors) {
      final vOther = pHouse.placeOf(vSensor.name);
      if (vOther.room.trim() != vRoom || vOther.outdoor || vOther.spot == SensorSpot.heat) {
        continue;
      }
      final vGap = meanGap(
        vProbe,
        [for (final vReading in vSensor.readings) vReading],
        vFrom,
        vTo,
        pHumidity: false,
      );
      if (vGap != null) {
        vGaps.add(vGap - (vOther.offset ?? 0));
      }
    }
    if (vGaps.isNotEmpty) {
      rOffsets.add(
        ClimOffset(
          probeId: vEntry.key,
          name: vEntry.value,
          room: vRoom,
          gap: vGaps.reduce((pA, pB) => pA + pB) / vGaps.length,
        ),
      );
    }
  }
  rOffsets.sort((pA, pB) => pB.gap.abs().compareTo(pA.gap.abs()));

  return rOffsets;
}
