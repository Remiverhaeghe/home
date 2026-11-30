/// Vieux relevés : au-delà de deux ans, ils alourdissent le fichier sans changer les courbes
/// utiles. Home les propose à l'archivage en CSV compressé, puis les retire.
library;

import 'reading.dart';

/// Âge à partir duquel un relevé est dit ancien.
const oldReadingAfter = Duration(days: 730);

/// Nombre de relevés plus vieux que [pAfter], tous capteurs confondus.
int oldReadingCount(List<Sensor> pSensors, DateTime pNow, {Duration pAfter = oldReadingAfter}) {
  final vLimit = pNow.subtract(pAfter);
  var rCount = 0;
  for (final vSensor in pSensors) {
    rCount += vSensor.readings.where((pReading) => pReading.at.isBefore(vLimit)).length;
  }

  return rCount;
}

/// Un relevé par ligne : capteur, date ISO, température, humidité. Les noms sont protégés par des
/// guillemets, un guillemet dans un nom est doublé.
String oldReadingsCsv(List<Sensor> pSensors, DateTime pNow, {Duration pAfter = oldReadingAfter}) {
  final vLimit = pNow.subtract(pAfter);
  final vBuffer = StringBuffer('capteur,date,temperature,humidite\n');
  for (final vSensor in pSensors) {
    final vName = '"${vSensor.name.replaceAll('"', '""')}"';
    for (final vReading in vSensor.readings) {
      if (vReading.at.isBefore(vLimit)) {
        vBuffer.writeln(
          '$vName,${vReading.at.toIso8601String()},'
          '${vReading.temp.toStringAsFixed(1)},${vReading.humidity.toStringAsFixed(0)}',
        );
      }
    }
  }

  return vBuffer.toString();
}

/// Les capteurs sans leurs vieux relevés ; un capteur qui n'a plus aucun relevé est gardé, vide.
List<Sensor> withoutOldReadings(
  List<Sensor> pSensors,
  DateTime pNow, {
  Duration pAfter = oldReadingAfter,
}) {
  final vLimit = pNow.subtract(pAfter);

  return [
    for (final vSensor in pSensors)
      Sensor(
        name: vSensor.name,
        label: vSensor.label,
        readings: [
          for (final vReading in vSensor.readings)
            if (!vReading.at.isBefore(vLimit)) vReading,
        ],
      ),
  ];
}

/// Nom du fichier d'archive des vieux relevés.
String oldReadingsFileName(DateTime pNow) =>
    'home-releves-anciens-${pNow.year}-${pNow.month.toString().padLeft(2, '0')}-'
    '${pNow.day.toString().padLeft(2, '0')}.csv.gz';
