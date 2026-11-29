/// Capteurs muets depuis des jours : une pile à plat ou un capteur déplacé qui encombre la liste.
/// Home propose de les archiver (relevés enregistrés dans un fichier, puis retirés de la liste).
library;

import 'reading.dart';

/// Au bout de ce silence, un capteur est proposé à l'archivage.
const silentSensorAfter = Duration(days: 7);

class SilentSensor {
  const SilentSensor({required this.sensor, required this.last, required this.silentFor});

  final Sensor sensor;

  /// Date du dernier relevé.
  final DateTime last;
  final Duration silentFor;
}

/// Capteurs dont le dernier relevé date de plus de [pAfter], le plus silencieux d'abord. Un capteur
/// sans aucun relevé n'est pas listé : il n'y a rien à archiver ni de date de silence.
List<SilentSensor> silentSensors(
  List<Sensor> pSensors,
  DateTime pNow, {
  Duration pAfter = silentSensorAfter,
}) {
  final rSilent = <SilentSensor>[];
  for (final vSensor in pSensors) {
    final vLast = vSensor.last?.at;
    if (vLast == null) {
      continue;
    }
    final vFor = pNow.difference(vLast);
    if (vFor > pAfter) {
      rSilent.add(SilentSensor(sensor: vSensor, last: vLast, silentFor: vFor));
    }
  }
  rSilent.sort((pA, pB) => pB.silentFor.compareTo(pA.silentFor));

  return rSilent;
}

/// Nom de fichier d'archive pour un capteur : lettres, chiffres, tiret et soulignement seulement.
String archiveFileName(String pSensorName) {
  final vSafe = pSensorName
      .replaceAll(RegExp(r'[^A-Za-z0-9_-]+'), '_')
      .replaceAll(RegExp(r'^_+|_+$'), '');

  return 'home-archive-${vSafe.isEmpty ? 'capteur' : vSafe}.json';
}
