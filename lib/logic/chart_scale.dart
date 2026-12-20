/// Échelle de température de la courbe d'un capteur. Quand l'extérieur est très loin de
/// l'intérieur (-15 °C dehors, 24 °C dedans), une échelle commune écrase la courbe de l'intérieur
/// dans une bande étroite : l'extérieur prend alors son échelle propre. Pur calcul, sans Flutter.
library;

/// Part de l'écart total qu'au moins l'intérieur doit occuper pour garder une échelle commune.
const _sharedRatio = 2.5;

/// Écart minimal retenu pour l'intérieur, pour qu'un intérieur très stable ne force pas le calcul.
const _minIndoorSpan = 3.0;

class TempScale {
  const TempScale({
    required this.low,
    required this.high,
    required this.outdoorLow,
    required this.outdoorHigh,
    required this.separate,
  });

  /// Bornes de l'axe de température (celles de l'intérieur quand [separate]).
  final double low;
  final double high;

  /// Bornes propres de l'extérieur ; égales à [low] et [high] tant que l'échelle est commune.
  final double outdoorLow;
  final double outdoorHigh;

  /// Vrai quand l'extérieur a sa propre échelle.
  final bool separate;
}

/// Échelle pour les températures [pIndoor] (min et max de chaque paquet) et [pOutdoor].
TempScale tempScale(Iterable<double> pIndoor, Iterable<double> pOutdoor) {
  final vIndoor = pIndoor.toList();
  final vOutdoor = pOutdoor.toList();
  double lowOf(List<double> pValues) => pValues.reduce((pA, pB) => pA < pB ? pA : pB);
  double highOf(List<double> pValues) => pValues.reduce((pA, pB) => pA > pB ? pA : pB);
  if (vIndoor.isEmpty) {
    final vAll = vOutdoor.isEmpty ? const [0.0] : vOutdoor;

    return TempScale(
      low: lowOf(vAll),
      high: highOf(vAll),
      outdoorLow: lowOf(vAll),
      outdoorHigh: highOf(vAll),
      separate: false,
    );
  }
  final vInLow = lowOf(vIndoor);
  final vInHigh = highOf(vIndoor);
  if (vOutdoor.isEmpty) {
    return TempScale(
      low: vInLow,
      high: vInHigh,
      outdoorLow: vInLow,
      outdoorHigh: vInHigh,
      separate: false,
    );
  }
  final vOutLow = lowOf(vOutdoor);
  final vOutHigh = highOf(vOutdoor);
  final vLow = vInLow < vOutLow ? vInLow : vOutLow;
  final vHigh = vInHigh > vOutHigh ? vInHigh : vOutHigh;
  final vInSpan = vInHigh - vInLow < _minIndoorSpan ? _minIndoorSpan : vInHigh - vInLow;
  if (vHigh - vLow <= vInSpan * _sharedRatio) {
    return TempScale(
      low: vLow,
      high: vHigh,
      outdoorLow: vLow,
      outdoorHigh: vHigh,
      separate: false,
    );
  }

  return TempScale(
    low: vInLow,
    high: vInHigh,
    outdoorLow: vOutLow,
    outdoorHigh: vOutHigh,
    separate: true,
  );
}
