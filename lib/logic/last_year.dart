/// Même période l'an dernier : la température et l'humidité moyennes des derniers jours, comparées
/// à celles des mêmes dates un an plus tôt. Sans assez de relevés d'un côté, rien n'est comparé.
library;

import 'reading.dart';

/// Nombre minimal de relevés dans chacune des deux périodes.
const lastYearMinReadings = 48;

class YearComparison {
  const YearComparison({
    required this.days,
    required this.tempNow,
    required this.tempBefore,
    required this.humidityNow,
    required this.humidityBefore,
  });

  final int days;
  final double tempNow;
  final double tempBefore;
  final double humidityNow;
  final double humidityBefore;

  /// Écart de température, cette année moins l'an dernier.
  double get tempDelta => tempNow - tempBefore;

  double get humidityDelta => humidityNow - humidityBefore;
}

DateTime _yearAgo(DateTime pAt) => DateTime(pAt.year - 1, pAt.month, pAt.day, pAt.hour, pAt.minute);

({double temp, double humidity, int count}) _mean(
  List<Reading> pReadings,
  DateTime pFrom,
  DateTime pTo,
) {
  var vTemp = 0.0;
  var vHumidity = 0.0;
  var vCount = 0;
  for (final vReading in pReadings) {
    if (vReading.at.isAfter(pFrom) && !vReading.at.isAfter(pTo)) {
      vTemp += vReading.temp;
      vHumidity += vReading.humidity;
      vCount++;
    }
  }

  return vCount == 0
      ? (temp: 0, humidity: 0, count: 0)
      : (temp: vTemp / vCount, humidity: vHumidity / vCount, count: vCount);
}

/// Les [pDays] derniers jours avant [pNow] contre les mêmes dates un an plus tôt ; null quand l'une
/// des deux périodes a moins de [lastYearMinReadings] relevés.
YearComparison? sameWindowLastYear(List<Reading> pReadings, DateTime pNow, {int pDays = 30}) {
  final vFrom = pNow.subtract(Duration(days: pDays));
  final vNow = _mean(pReadings, vFrom, pNow);
  final vBefore = _mean(pReadings, _yearAgo(vFrom), _yearAgo(pNow));
  if (vNow.count < lastYearMinReadings || vBefore.count < lastYearMinReadings) {
    return null;
  }

  return YearComparison(
    days: pDays,
    tempNow: vNow.temp,
    tempBefore: vBefore.temp,
    humidityNow: vNow.humidity,
    humidityBefore: vBefore.humidity,
  );
}
