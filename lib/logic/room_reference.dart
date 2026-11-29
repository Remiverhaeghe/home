/// Température de référence d'une pièce quand le capteur Bluetooth ne répond plus : on prend le
/// relevé du capteur s'il est récent, sinon celui de la climatisation, sinon celui du poêle.
library;

enum ReferenceSource { sensor, ac, stove }

typedef TimedTemp = ({DateTime at, double temp});

typedef RoomReference = ({double temp, DateTime at, ReferenceSource source});

/// Au-delà, un relevé n'est plus une référence : trois tours de relevé de 5 minutes sans nouvelle.
const referenceMaxAge = Duration(minutes: 15);

TimedTemp? _freshest(List<TimedTemp> pReadings, DateTime pNow, Duration pMaxAge) {
  TimedTemp? rBest;
  for (final vReading in pReadings) {
    if (vReading.at.isAfter(pNow) || pNow.difference(vReading.at) > pMaxAge) {
      continue;
    }
    if (rBest == null || vReading.at.isAfter(rBest.at)) {
      rBest = vReading;
    }
  }

  return rBest;
}

/// Référence de la pièce à [pNow], ou null quand aucune source n'est assez récente. Un relevé du
/// futur (horloge déréglée) est ignoré.
RoomReference? roomReference({
  required DateTime pNow,
  List<TimedTemp> pSensor = const [],
  List<TimedTemp> pAc = const [],
  List<TimedTemp> pStove = const [],
  Duration pMaxAge = referenceMaxAge,
}) {
  for (final (vSource, vReadings) in [
    (ReferenceSource.sensor, pSensor),
    (ReferenceSource.ac, pAc),
    (ReferenceSource.stove, pStove),
  ]) {
    final vBest = _freshest(vReadings, pNow, pMaxAge);
    if (vBest != null) {
      return (temp: vBest.temp, at: vBest.at, source: vSource);
    }
  }

  return null;
}
