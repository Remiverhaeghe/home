/// Étalonnage automatique : deux capteurs posés côte à côte doivent lire la même chose, l'écart
/// stable entre eux dit de combien recaler l'un sur l'autre. Si l'écart varie, les capteurs ne sont
/// pas côte à côte (ou l'un est près d'une source de chaleur) et rien n'est conseillé.
library;

import 'reading.dart';

/// Deux relevés sont appariés quand ils sont pris à moins de cet écart l'un de l'autre.
const calibrationPairWindow = Duration(minutes: 5);

/// Nombre minimal de paires pour conseiller quoi que ce soit.
const calibrationMinPairs = 24;

/// Écart interquartile maximal des écarts pour dire que les capteurs lisent la même chose.
const calibrationMaxSpread = 0.3;

/// Écart médian en dessous duquel il n'y a rien à recaler.
const calibrationMinGap = 0.2;

class CalibrationAdvice {
  const CalibrationAdvice({
    required this.pairs,
    required this.medianGap,
    required this.spread,
    required this.offsetForB,
  });

  /// Nombre de paires de relevés comparées.
  final int pairs;

  /// Écart médian A moins B, en °C.
  final double medianGap;

  /// Écart interquartile des écarts : petit, il dit que l'écart est stable.
  final double spread;

  /// Décalage à donner au capteur B pour qu'il lise comme A, au dixième de degré.
  final double offsetForB;

  /// Les capteurs lisent la même chose à un écart stable près : le conseil vaut.
  bool get reliable => spread <= calibrationMaxSpread;

  /// Le recalage est utile : fiable et assez grand.
  bool get needed => reliable && medianGap.abs() >= calibrationMinGap;
}

double _quantile(List<double> pSorted, double pShare) {
  final vIndex = (pSorted.length - 1) * pShare;
  final vLow = vIndex.floor();
  final vHigh = vIndex.ceil();

  return pSorted[vLow] + (pSorted[vHigh] - pSorted[vLow]) * (vIndex - vLow);
}

/// Écarts de température A moins B entre les relevés pris à moins de [calibrationPairWindow] l'un de
/// l'autre ; chaque relevé de B ne sert qu'une fois.
List<double> pairedGaps(List<Reading> pA, List<Reading> pB) {
  final vA = [...pA]..sort((pX, pY) => pX.at.compareTo(pY.at));
  final vB = [...pB]..sort((pX, pY) => pX.at.compareTo(pY.at));
  final rGaps = <double>[];
  var vStart = 0;
  for (final vReading in vA) {
    while (vStart < vB.length &&
        vB[vStart].at.isBefore(vReading.at.subtract(calibrationPairWindow))) {
      vStart++;
    }
    var vBest = -1;
    var vBestGap = calibrationPairWindow + const Duration(seconds: 1);
    for (var vAt = vStart; vAt < vB.length; vAt++) {
      final vDistance = vB[vAt].at.difference(vReading.at).abs();
      if (vB[vAt].at.isAfter(vReading.at.add(calibrationPairWindow))) {
        break;
      }
      if (vDistance < vBestGap) {
        vBest = vAt;
        vBestGap = vDistance;
      }
    }
    if (vBest >= 0) {
      rGaps.add(vReading.temp - vB[vBest].temp);
      vStart = vBest + 1;
    }
  }

  return rGaps;
}

/// Conseil de recalage de B sur A d'après leurs relevés communs ; null avec moins de
/// [calibrationMinPairs] paires. [pReferenceOffset] est le décalage déjà donné à A, que B doit
/// suivre.
CalibrationAdvice? calibrationAdvice(
  List<Reading> pA,
  List<Reading> pB, {
  double pReferenceOffset = 0,
}) {
  final vGaps = pairedGaps(pA, pB);
  if (vGaps.length < calibrationMinPairs) {
    return null;
  }
  final vSorted = [...vGaps]..sort();
  final vMedian = _quantile(vSorted, 0.5);

  return CalibrationAdvice(
    pairs: vGaps.length,
    medianGap: vMedian,
    spread: _quantile(vSorted, 0.75) - _quantile(vSorted, 0.25),
    offsetForB: ((vMedian + pReferenceOffset) * 10).round() / 10,
  );
}
