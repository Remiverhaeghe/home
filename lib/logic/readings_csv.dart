/// Export des relevés d'un capteur en CSV, pour un tableur : séparateur « ; » et virgule décimale,
/// comme l'ouvre Excel en français.
library;

import 'probes.dart';
import 'reading.dart';

/// Périodes proposées à l'export, en jours ; null pour tout l'historique.
const csvPeriods = <int?>[7, 30, 365, null];

String _two(int pValue) => pValue.toString().padLeft(2, '0');

String _date(DateTime pAt) =>
    '${pAt.year}-${_two(pAt.month)}-${_two(pAt.day)} ${_two(pAt.hour)}:${_two(pAt.minute)}';

String _number(double pValue) => pValue.toStringAsFixed(1).replaceAll('.', ',');

/// Une ligne par relevé des [pDays] derniers jours avant le dernier relevé (tout si null), du plus
/// ancien au plus récent, précédée de l'en-tête.
String readingsCsv(List<Reading> pReadings, {int? pDays}) {
  final vLast = pReadings.isEmpty ? null : pReadings.last.at;
  final vFrom = pDays == null || vLast == null ? null : vLast.subtract(Duration(days: pDays));
  final vBuffer = StringBuffer('date;temperature_c;humidite_pct\n');
  for (final vReading in pReadings) {
    if (vFrom == null || vReading.at.isAfter(vFrom)) {
      vBuffer.writeln(
        '${_date(vReading.at)};${_number(vReading.temp)};${_number(vReading.humidity)}',
      );
    }
  }

  return vBuffer.toString();
}

/// Même export pour une sonde : la colonne d'humidité n'est remplie que quand l'appareil la donne.
String probeReadingsCsv(List<ProbeReading> pReadings, {int? pDays}) {
  final vLast = pReadings.isEmpty ? null : pReadings.last.at;
  final vFrom = pDays == null || vLast == null ? null : vLast.subtract(Duration(days: pDays));
  final vBuffer = StringBuffer('date;temperature_c;humidite_pct\n');
  for (final vReading in pReadings) {
    if (vFrom == null || vReading.at.isAfter(vFrom)) {
      final vHumidity = vReading.humidity == null ? '' : _number(vReading.humidity!);
      vBuffer.writeln('${_date(vReading.at)};${_number(vReading.temp)};$vHumidity');
    }
  }

  return vBuffer.toString();
}

/// Les relevés de tous les capteurs [pNames] d'une pièce, rangés du plus ancien au plus récent.
List<Reading> roomReadings(List<Sensor> pSensors, Iterable<String> pNames) =>
    [
      for (final vSensor in pSensors)
        if (pNames.contains(vSensor.name)) ...vSensor.readings,
    ]..sort((pA, pB) => pA.at.compareTo(pB.at));
