/// Quand les capteurs d'une pièce ne répondent plus (téléphone loin de la maison, piles), leur
/// dernier relevé reste affiché des jours durant. Les clims, elles, continuent de mesurer la pièce :
/// leur sonde prend alors le relais, pour l'affichage comme pour la dynamique thermique.
library;

import 'house.dart';
import 'probes.dart';
import 'reading.dart';

/// Au-delà de cet âge, le dernier relevé d'un capteur ne dit plus l'état de la pièce.
const sensorStaleAfter = Duration(hours: 3);

/// Vrai quand le dernier relevé de [pSensor] date de plus de [sensorStaleAfter] : l'affichage est
/// alors figé sur une valeur ancienne.
bool isFrozen(Sensor pSensor, DateTime pNow) {
  final vLast = pSensor.last;

  return vLast != null && pNow.difference(vLast.at) > sensorStaleAfter;
}

/// Une sonde de clim ne compte que si elle a un relevé de moins de cet âge.
const probeFreshFor = Duration(hours: 2);

/// Capteurs à utiliser, et pièces où une clim a remplacé les capteurs périmés.
class ClimFallback {
  const ClimFallback({required this.sensors, this.rooms = const {}});

  final List<Sensor> sensors;

  /// Pièces (en minuscules) dont les capteurs sont périmés et remplacés par une clim.
  final Set<String> rooms;
}

bool _isClimProbe(String pId) => pId.startsWith('clim:') || pId.startsWith('onecta:');

/// Remplace, pièce par pièce, les capteurs tous périmés par la sonde des clims de la pièce.
///
/// Une pièce dont un capteur au moins est frais est laissée telle quelle. Sans clim fraîche dans
/// la pièce, les capteurs périmés restent (mieux vaut une vieille valeur que rien). La sonde du
/// poêle n'est jamais prise : elle mesure près d'une source de chaleur. L'humidité vient de la
/// clim quand elle la donne, sinon du dernier relevé du capteur périmé. Le [pHouse] range les
/// sondes par leur identifiant (`clim:adresse`), comme pour les écarts de la pièce.
ClimFallback withClimFallback({
  required List<Sensor> pSensors,
  required ProbeLog pProbes,
  required Map<String, String> pProbeNames,
  required House pHouse,
  required DateTime pNow,
}) {
  final vStaleByRoom = <String, List<Sensor>>{};
  final vFreshRooms = <String>{};
  for (final vSensor in pSensors) {
    final vPlace = pHouse.placeOf(vSensor.name);
    final vRoom = vPlace.room.trim().toLowerCase();
    final vLast = vSensor.last;
    if (vPlace.outdoor || vRoom.isEmpty || vLast == null) {
      continue;
    }
    if (pNow.difference(vLast.at) <= sensorStaleAfter) {
      vFreshRooms.add(vRoom);
    } else {
      vStaleByRoom.putIfAbsent(vRoom, () => []).add(vSensor);
    }
  }
  final vSubstitutes = <String, List<Sensor>>{};
  for (final vId in pProbes.series.keys) {
    final vPlace = pHouse.placeOf(vId);
    final vRoom = vPlace.room.trim().toLowerCase();
    final vLast = pProbes.lastOf(vId);
    if (!_isClimProbe(vId) ||
        vPlace.outdoor ||
        !vStaleByRoom.containsKey(vRoom) ||
        vFreshRooms.contains(vRoom) ||
        vLast == null ||
        pNow.difference(vLast.at) > probeFreshFor) {
      continue;
    }
    final vHumidity = _staleHumidity(vStaleByRoom[vRoom]!);
    vSubstitutes
        .putIfAbsent(vRoom, () => [])
        .add(
          Sensor(
            name: vId,
            label: pProbeNames[vId],
            readings: [
              for (final vReading in pProbes.of(vId))
                Reading(
                  at: vReading.at,
                  temp: vReading.temp,
                  humidity: vReading.humidity ?? vHumidity,
                ),
            ],
          ),
        );
  }
  final vReplaced = vSubstitutes.keys.toSet();
  final vKept = [
    for (final vSensor in pSensors)
      if (!vReplaced.contains(pHouse.placeOf(vSensor.name).room.trim().toLowerCase()) ||
          pHouse.placeOf(vSensor.name).outdoor ||
          vSensor.last == null ||
          pNow.difference(vSensor.last!.at) <= sensorStaleAfter)
        vSensor,
  ];

  return ClimFallback(
    sensors: [...vKept, for (final vList in vSubstitutes.values) ...vList],
    rooms: vReplaced,
  );
}

double _staleHumidity(List<Sensor> pStale) {
  final vValues = [for (final vSensor in pStale) vSensor.last!.humidity];

  return vValues.reduce((pA, pB) => pA + pB) / vValues.length;
}
