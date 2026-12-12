/// Décalage dans le temps entre les courbes de deux pièces : quand l'une chauffe, combien de
/// minutes plus tard l'autre suit-elle ? Un décalage court dit une porte ouverte ou un passage d'air.
library;

import 'dart:math';

import 'reading.dart';

/// Pas de la grille de comparaison.
const lagStepMinutes = 10;

/// Décalage maximal cherché, de chaque côté.
const lagMaxSteps = 12;

/// Variations communes exigées pour juger.
const lagMinPairs = 100;

/// Corrélation minimale pour dire que deux pièces se suivent.
const lagMinCorrelation = 0.4;

/// Résultat : [minutes] est positif quand [second] suit [first], négatif quand c'est l'inverse.
class RoomLag {
  const RoomLag({required this.minutes, required this.correlation});

  final int minutes;
  final double correlation;
}

/// Température moyenne par case de [lagStepMinutes] sur les [pDays] derniers jours ; null quand la
/// case n'a aucun relevé.
List<double?> _grid(List<Reading> pReadings, DateTime pNow, int pDays) {
  final vStart = pNow.subtract(Duration(days: pDays));
  final vCount = pDays * 24 * 60 ~/ lagStepMinutes;
  final vSums = List<double>.filled(vCount, 0);
  final vCounts = List<int>.filled(vCount, 0);
  for (final vReading in pReadings) {
    final vIndex = vReading.at.difference(vStart).inMinutes ~/ lagStepMinutes;
    if (!vReading.at.isBefore(vStart) && vIndex >= 0 && vIndex < vCount) {
      vSums[vIndex] += vReading.temp;
      vCounts[vIndex]++;
    }
  }

  return [
    for (var vIndex = 0; vIndex < vCount; vIndex++)
      vCounts[vIndex] == 0 ? null : vSums[vIndex] / vCounts[vIndex],
  ];
}

double? _correlation(List<double> pA, List<double> pB) {
  if (pA.length < lagMinPairs) {
    return null;
  }
  final vMeanA = pA.reduce((pX, pY) => pX + pY) / pA.length;
  final vMeanB = pB.reduce((pX, pY) => pX + pY) / pB.length;
  var vCross = 0.0;
  var vVarA = 0.0;
  var vVarB = 0.0;
  for (var vIndex = 0; vIndex < pA.length; vIndex++) {
    final vDa = pA[vIndex] - vMeanA;
    final vDb = pB[vIndex] - vMeanB;
    vCross += vDa * vDb;
    vVarA += vDa * vDa;
    vVarB += vDb * vDb;
  }

  return vVarA == 0 || vVarB == 0 ? null : vCross / sqrt(vVarA * vVarB);
}

/// Décalage qui rapproche le plus les variations de [pFirst] et de [pSecond] ; null s'il n'y a pas
/// assez de variations communes ou si aucune corrélation n'atteint [lagMinCorrelation].
RoomLag? roomLag(List<Reading> pFirst, List<Reading> pSecond, DateTime pNow, {int pDays = 7}) {
  final vA = _grid(pFirst, pNow, pDays);
  final vB = _grid(pSecond, pNow, pDays);
  RoomLag? rBest;
  for (var vShift = -lagMaxSteps; vShift <= lagMaxSteps; vShift++) {
    final vDa = <double>[];
    final vDb = <double>[];
    for (var vIndex = 1; vIndex < vA.length; vIndex++) {
      final vJ = vIndex + vShift;
      if (vJ < 1 || vJ >= vB.length) {
        continue;
      }
      final vA0 = vA[vIndex - 1];
      final vA1 = vA[vIndex];
      final vB0 = vB[vJ - 1];
      final vB1 = vB[vJ];
      if (vA0 == null || vA1 == null || vB0 == null || vB1 == null) {
        continue;
      }
      vDa.add(vA1 - vA0);
      vDb.add(vB1 - vB0);
    }
    final vCorrelation = _correlation(vDa, vDb);
    if (vCorrelation != null &&
        vCorrelation >= lagMinCorrelation &&
        (rBest == null || vCorrelation > rBest.correlation)) {
      rBest = RoomLag(minutes: vShift * lagStepMinutes, correlation: vCorrelation);
    }
  }

  return rBest;
}
