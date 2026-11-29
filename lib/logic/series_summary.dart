/// Ce qu'une courbe dit en quelques mots, pour un lecteur d'écran qui ne voit pas le tracé : où
/// elle est la plus basse, la plus haute, et où elle finit.
class SeriesSummary {
  const SeriesSummary({
    required this.count,
    required this.lowIndex,
    required this.highIndex,
    required this.low,
    required this.high,
    required this.last,
  });

  final int count;

  /// Rang de la première valeur la plus basse et de la première la plus haute.
  final int lowIndex;
  final int highIndex;
  final double low;
  final double high;
  final double last;

  /// Vrai quand la courbe ne bouge pas (écart d'un dixième ou moins) : inutile de citer deux
  /// extrêmes qui sont la même valeur.
  bool get isFlat => high - low <= 0.1 + 1e-9;
}

/// Résumé d'une série de valeurs ; null sous deux valeurs, où il n'y a pas de courbe à décrire.
SeriesSummary? summarizeSeries(List<double> pValues) {
  if (pValues.length < 2) {
    return null;
  }
  var vLowIndex = 0;
  var vHighIndex = 0;
  for (var vIndex = 1; vIndex < pValues.length; vIndex++) {
    if (pValues[vIndex] < pValues[vLowIndex]) {
      vLowIndex = vIndex;
    }
    if (pValues[vIndex] > pValues[vHighIndex]) {
      vHighIndex = vIndex;
    }
  }

  return SeriesSummary(
    count: pValues.length,
    lowIndex: vLowIndex,
    highIndex: vHighIndex,
    low: pValues[vLowIndex],
    high: pValues[vHighIndex],
    last: pValues.last,
  );
}
