/// Données de la courbe détaillée d'un capteur : fenêtre de temps, regroupement des relevés en
/// paquets réguliers (moyenne, minimum et maximum de chaque paquet), trous signalés et bilan de la
/// fenêtre. Pur calcul, sans Flutter.
library;

import 'analysis.dart' show maxGap;
import 'reading.dart';

/// Durée montrée par la courbe.
enum ChartSpan { day, week, month, all }

/// Durée de la fenêtre, null pour « tout ».
Duration? chartSpanLength(ChartSpan pSpan) => switch (pSpan) {
  ChartSpan.day => const Duration(hours: 24),
  ChartSpan.week => const Duration(days: 7),
  ChartSpan.month => const Duration(days: 30),
  ChartSpan.all => null,
};

/// Nombre maximal de paquets : assez pour la forme, peu pour que le toucher reste précis.
const chartMaxPoints = 96;

/// Un paquet de relevés.
class ChartPoint {
  const ChartPoint({
    required this.at,
    required this.temp,
    required this.tempMin,
    required this.tempMax,
    required this.humidity,
    required this.gapBefore,
  });

  /// Instant moyen des relevés du paquet.
  final DateTime at;
  final double temp;
  final double tempMin;
  final double tempMax;
  final double humidity;

  /// Vrai quand un trou de relevés sépare ce paquet du précédent : la courbe s'y interrompt.
  final bool gapBefore;
}

/// Fenêtre de la courbe : finit au dernier relevé (un capteur muet garde sa courbe), commence
/// [pSpan] plus tôt ou au premier relevé. Null sans relevé.
({DateTime from, DateTime to})? chartWindow(List<Reading> pReadings, ChartSpan pSpan) {
  if (pReadings.isEmpty) {
    return null;
  }
  final vTo = pReadings.last.at;
  final vLength = chartSpanLength(pSpan);
  final vStart = vLength == null ? pReadings.first.at : vTo.subtract(vLength);
  final vFrom = vStart.isBefore(pReadings.first.at) ? pReadings.first.at : vStart;

  return (from: vFrom, to: vTo);
}

/// Les relevés de la fenêtre regroupés en au plus [chartMaxPoints] paquets de même durée.
List<ChartPoint> bucketReadings(
  List<Reading> pReadings, {
  required DateTime pFrom,
  required DateTime pTo,
  int pMaxPoints = chartMaxPoints,
}) {
  final vInside = [
    for (final vReading in pReadings)
      if (!vReading.at.isBefore(pFrom) && !vReading.at.isAfter(pTo)) vReading,
  ];
  if (vInside.isEmpty) {
    return [];
  }
  final vSpanMs = pTo.difference(pFrom).inMilliseconds;
  final vBucketMs = vSpanMs <= 0 ? 1 : vSpanMs ~/ pMaxPoints + 1;
  final vBuckets = <int, List<Reading>>{};
  for (final vReading in vInside) {
    final vIndex = vReading.at.difference(pFrom).inMilliseconds ~/ vBucketMs;
    vBuckets.putIfAbsent(vIndex, () => []).add(vReading);
  }
  final vKeys = vBuckets.keys.toList()..sort();
  final vThreshold = Duration(
    milliseconds: vBucketMs * 3 > maxGap.inMilliseconds ? vBucketMs * 3 : maxGap.inMilliseconds,
  );
  final rPoints = <ChartPoint>[];
  for (final vKey in vKeys) {
    final vGroup = vBuckets[vKey]!;
    final vCount = vGroup.length;
    final vMeanMs =
        vGroup.map((pR) => pR.at.millisecondsSinceEpoch).reduce((pA, pB) => pA + pB) ~/ vCount;
    final vAt = DateTime.fromMillisecondsSinceEpoch(vMeanMs);
    rPoints.add(
      ChartPoint(
        at: vAt,
        temp: vGroup.map((pR) => pR.temp).reduce((pA, pB) => pA + pB) / vCount,
        tempMin: vGroup.map((pR) => pR.temp).reduce((pA, pB) => pA < pB ? pA : pB),
        tempMax: vGroup.map((pR) => pR.temp).reduce((pA, pB) => pA > pB ? pA : pB),
        humidity: vGroup.map((pR) => pR.humidity).reduce((pA, pB) => pA + pB) / vCount,
        gapBefore: rPoints.isNotEmpty && vAt.difference(rPoints.last.at) > vThreshold,
      ),
    );
  }

  return rPoints;
}

/// Bilan d'une fenêtre : extrêmes avec leur instant, et moyennes.
class ChartStats {
  const ChartStats({
    required this.tempMin,
    required this.tempMinAt,
    required this.tempMax,
    required this.tempMaxAt,
    required this.tempMean,
    required this.humidityMin,
    required this.humidityMax,
    required this.humidityMean,
  });

  final double tempMin;
  final DateTime tempMinAt;
  final double tempMax;
  final DateTime tempMaxAt;
  final double tempMean;
  final double humidityMin;
  final double humidityMax;
  final double humidityMean;
}

/// Bilan des relevés de la fenêtre ; null sans relevé.
ChartStats? chartStats(List<Reading> pReadings, {required DateTime pFrom, required DateTime pTo}) {
  final vInside = [
    for (final vReading in pReadings)
      if (!vReading.at.isBefore(pFrom) && !vReading.at.isAfter(pTo)) vReading,
  ];
  if (vInside.isEmpty) {
    return null;
  }
  var vLow = vInside.first;
  var vHigh = vInside.first;
  var vHumidityLow = vInside.first.humidity;
  var vHumidityHigh = vInside.first.humidity;
  for (final vReading in vInside) {
    if (vReading.temp < vLow.temp) {
      vLow = vReading;
    }
    if (vReading.temp > vHigh.temp) {
      vHigh = vReading;
    }
    if (vReading.humidity < vHumidityLow) {
      vHumidityLow = vReading.humidity;
    }
    if (vReading.humidity > vHumidityHigh) {
      vHumidityHigh = vReading.humidity;
    }
  }

  return ChartStats(
    tempMin: vLow.temp,
    tempMinAt: vLow.at,
    tempMax: vHigh.temp,
    tempMaxAt: vHigh.at,
    tempMean: vInside.map((pR) => pR.temp).reduce((pA, pB) => pA + pB) / vInside.length,
    humidityMin: vHumidityLow,
    humidityMax: vHumidityHigh,
    humidityMean: vInside.map((pR) => pR.humidity).reduce((pA, pB) => pA + pB) / vInside.length,
  );
}
