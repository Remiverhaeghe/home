/// Outils sur les données de Home : place prise par chaque fichier, et purge des vieux relevés.
library;

import 'dart:convert';

import 'reading.dart';

/// Place prise par un fichier de données.
class DataSize {
  const DataSize({required this.name, required this.bytes});

  final String name;
  final int bytes;
}

/// Taille de chaque fichier en octets, du plus gros au plus petit.
List<DataSize> dataSizes(Map<String, String> pFiles) =>
    [
      for (final vEntry in pFiles.entries)
        DataSize(name: vEntry.key, bytes: utf8.encode(vEntry.value).length),
    ]..sort((pA, pB) {
      final vBySize = pB.bytes.compareTo(pA.bytes);

      return vBySize != 0 ? vBySize : pA.name.compareTo(pB.name);
    });

/// Au-delà de cette taille totale, l'appli conseille de purger ou d'archiver : chaque ouverture
/// relit tous les relevés, et le téléphone finit par ramer.
const dataSizeAlertBytes = 20 * 1024 * 1024;

/// Vrai quand les données pèsent assez pour conseiller de faire de la place.
bool dataSizeAlert(int pTotalBytes) => pTotalBytes >= dataSizeAlertBytes;

/// « 812 o », « 1,4 Ko », « 2,3 Mo » : une décimale dès le Ko, virgule française.
String formatBytes(int pBytes) {
  if (pBytes < 1024) {
    return '$pBytes o';
  }
  final vUnits = ['Ko', 'Mo', 'Go'];
  var vValue = pBytes / 1024;
  var vIndex = 0;
  while (vValue >= 1024 && vIndex < vUnits.length - 1) {
    vValue /= 1024;
    vIndex++;
  }

  return '${vValue.toStringAsFixed(1).replaceAll('.', ',')} ${vUnits[vIndex]}';
}

/// Résultat d'une purge : les capteurs gardés et le nombre de relevés retirés.
typedef Purge = ({List<Sensor> sensors, int removed});

/// Retire les relevés d'avant [pBefore]. Les capteurs restent, même sans relevé.
Purge purgeReadings(List<Sensor> pSensors, DateTime pBefore) {
  var vRemoved = 0;
  final rSensors = <Sensor>[];
  for (final vSensor in pSensors) {
    final vKept = vSensor.readings.where((pR) => !pR.at.isBefore(pBefore)).toList();
    vRemoved += vSensor.readings.length - vKept.length;
    rSensors.add(Sensor(name: vSensor.name, readings: vKept, label: vSensor.label));
  }

  return (sensors: rSensors, removed: vRemoved);
}
