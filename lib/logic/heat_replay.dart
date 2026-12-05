/// Rejouer la journée : l'état des capteurs à une heure passée, d'après leurs relevés gardés.
library;

import 'reading.dart';

/// Ancienneté au plus d'un relevé pour compter à l'heure demandée.
const heatReplayMaxAge = Duration(hours: 3);

/// Les capteurs tels qu'ils étaient à `pAt` : chaque capteur garde ses relevés jusqu'à cette heure,
/// et disparaît s'il n'en a aucun de moins de [heatReplayMaxAge] avant elle.
List<Sensor> sensorsAt(List<Sensor> pSensors, DateTime pAt, {Duration maxAge = heatReplayMaxAge}) {
  final rSensors = <Sensor>[];
  for (final vSensor in pSensors) {
    final vUntil = vSensor.readings.where((pReading) => !pReading.at.isAfter(pAt)).toList();
    if (vUntil.isEmpty || pAt.difference(vUntil.last.at) > maxAge) {
      continue;
    }
    rSensors.add(Sensor(name: vSensor.name, readings: vUntil, label: vSensor.label));
  }

  return rSensors;
}

/// Les heures proposées au curseur : de `pSteps` pas de `pStep` avant `pNow` jusqu'à `pNow`.
List<DateTime> replayMoments(
  DateTime pNow, {
  int steps = 48,
  Duration step = const Duration(minutes: 30),
}) => [for (var vIndex = steps; vIndex >= 0; vIndex--) pNow.subtract(step * vIndex)];
