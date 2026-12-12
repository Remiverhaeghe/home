/// Ce que l'historique d'un capteur apporte aux relevés de l'appli : les trous de la période qu'il
/// couvre, ceux qu'il comble en partie et les relevés qui tombent dans un trou.
library;

import 'reading.dart';
import 'reading_gaps.dart';

/// Bilan d'un historique reçu, calculé avant de l'ajouter.
class HistoryFill {
  const HistoryFill({required this.gaps, required this.filled, required this.added});

  /// Trous des relevés de l'appli sur la période de l'historique.
  final int gaps;

  /// Parmi eux, ceux où l'historique a au moins un relevé.
  final int filled;

  /// Relevés de l'historique qui tombent dans un trou.
  final int added;
}

/// Compare les relevés de l'appli [pOwn] (du plus ancien au plus récent) à l'[pHistory] reçu.
HistoryFill historyFill(List<Reading> pOwn, List<Reading> pHistory) {
  if (pHistory.isEmpty) {
    return const HistoryFill(gaps: 0, filled: 0, added: 0);
  }
  final vFrom = pHistory
      .map((pReading) => pReading.at)
      .reduce((pA, pB) => pA.isBefore(pB) ? pA : pB);
  final vTo = pHistory.map((pReading) => pReading.at).reduce((pA, pB) => pA.isAfter(pB) ? pA : pB);
  var vGaps = 0;
  var vFilled = 0;
  var vAdded = 0;
  for (final vGap in readingGaps(pOwn)) {
    if (!vGap.end.isAfter(vFrom) || !vGap.start.isBefore(vTo)) {
      continue;
    }
    vGaps++;
    final vInside = pHistory
        .where((pReading) => pReading.at.isAfter(vGap.start) && pReading.at.isBefore(vGap.end))
        .length;
    if (vInside > 0) {
      vFilled++;
      vAdded += vInside;
    }
  }

  return HistoryFill(gaps: vGaps, filled: vFilled, added: vAdded);
}

/// Écart moyen de température, en °C, entre l'[pHistory] reçu et les relevés [pOwn] de l'appli pris
/// à moins de [pTolerance] d'un relevé de l'historique. Null sous [pMinPairs] paires : trop peu
/// pour parler d'un décalage entre le capteur et l'appli.
double? meanTempGap(
  List<Reading> pOwn,
  List<Reading> pHistory, {
  Duration pTolerance = const Duration(minutes: 5),
  int pMinPairs = 5,
}) {
  var vSum = 0.0;
  var vPairs = 0;
  for (final vHistory in pHistory) {
    Reading? vNearest;
    for (final vOwn in pOwn) {
      final vDelta = vOwn.at.difference(vHistory.at).abs();
      if (vDelta <= pTolerance &&
          (vNearest == null || vDelta < vNearest.at.difference(vHistory.at).abs())) {
        vNearest = vOwn;
      }
    }
    if (vNearest != null) {
      vSum += (vNearest.temp - vHistory.temp).abs();
      vPairs++;
    }
  }

  return vPairs < pMinPairs ? null : vSum / vPairs;
}
