/// Courbe d'un capteur : les moments où il n'a rien mesuré peuvent être comblés, à titre indicatif,
/// par la clim de la même pièce. Le capteur reste la référence : la clim n'est prise que dans ses
/// trous, jamais à sa place quand il a mesuré.
library;

import 'house.dart';
import 'probes.dart';
import 'reading.dart';
import 'reading_gaps.dart';

/// Relevés de la clim de la pièce du capteur [pSensorName], ou rien quand aucune clim n'y est rangée.
/// Si plusieurs clims sont dans la pièce, on garde celle qui a le plus de relevés. Ni le poêle ni
/// l'extérieur ne comptent.
List<ProbeReading> roomClimReadings(House pHouse, ProbeLog pProbes, String pSensorName) {
  final vRoom = pHouse.placeOf(pSensorName).room.trim().toLowerCase();
  if (vRoom.isEmpty) {
    return const [];
  }
  var rBest = const <ProbeReading>[];
  for (final vId in pProbes.series.keys) {
    final vPlace = pHouse.placeOf(vId);
    if ((!vId.startsWith('clim:') && !vId.startsWith('onecta:')) ||
        vPlace.outdoor ||
        vPlace.room.trim().toLowerCase() != vRoom) {
      continue;
    }
    if (pProbes.of(vId).length > rBest.length) {
      rBest = pProbes.of(vId);
    }
  }

  return rBest;
}

/// Relevés de la clim [pClim] qui tombent dans un trou de [pOwn] : à plus de [pGap] de tout relevé
/// du capteur. Sans relevé du capteur, tout est un trou. [pOwn] est rangé du plus ancien au plus récent.
List<Reading> climInGaps(
  List<Reading> pOwn,
  List<ProbeReading> pClim, {
  Duration pGap = readingGapMin,
}) {
  final rKept = <Reading>[];
  for (final vProbe in pClim) {
    if (!_hasNear(pOwn, vProbe.at, pGap)) {
      rKept.add(Reading(at: vProbe.at, temp: vProbe.temp, humidity: vProbe.humidity ?? 0));
    }
  }

  return rKept;
}

bool _hasNear(List<Reading> pSorted, DateTime pAt, Duration pGap) {
  var vLow = 0;
  var vHigh = pSorted.length;
  while (vLow < vHigh) {
    final vMid = (vLow + vHigh) ~/ 2;
    if (pSorted[vMid].at.isBefore(pAt)) {
      vLow = vMid + 1;
    } else {
      vHigh = vMid;
    }
  }
  final vAfter = vLow < pSorted.length && pSorted[vLow].at.difference(pAt) <= pGap;
  final vBefore = vLow > 0 && pAt.difference(pSorted[vLow - 1].at) <= pGap;

  return vAfter || vBefore;
}
