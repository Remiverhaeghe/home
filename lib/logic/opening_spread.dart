/// Quelles autres pièces ont refroidi après qu'une fenêtre a été soupçonnée ouverte dans l'une :
/// dit si le froid est resté dans la pièce ou a gagné les voisines.
library;

import 'open_window.dart';
import 'reading.dart';

/// Fenêtre de temps après le début de la chute, et baisse (°C) qui compte pour une voisine.
const spreadWithinMinutes = 90;
const spreadMinDrop = 0.5;

/// Noms des capteurs de [pOthers] dont la température a baissé d'au moins [spreadMinDrop] pendant
/// [spreadWithinMinutes] après [pWindow].
List<String> openingSpread(OpenWindow pWindow, List<Sensor> pOthers) {
  final vEnd = pWindow.since.add(const Duration(minutes: spreadWithinMinutes));
  final rNames = <String>[];
  for (final vSensor in pOthers) {
    final vAround = [
      for (final vReading in vSensor.readings)
        if (!vReading.at.isBefore(pWindow.since) && !vReading.at.isAfter(vEnd)) vReading,
    ];
    if (vAround.length < 3) {
      continue;
    }
    if (vAround.first.temp -
            vAround.map((pReading) => pReading.temp).reduce((pA, pB) => pA < pB ? pA : pB) >=
        spreadMinDrop) {
      rNames.add(vSensor.title);
    }
  }

  return rNames;
}
