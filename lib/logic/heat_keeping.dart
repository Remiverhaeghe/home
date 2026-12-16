/// Tenue en chaleur d'une pièce, rapportée à la température de dehors.
///
/// Une pièce qui se refroidit perd d'autant plus vite qu'il fait froid dehors (loi de Newton) :
/// vitesse de baisse = (dedans − dehors) / τ, où τ, en heures, est la constante de temps de la
/// pièce. τ ne dépend plus du temps qu'il fait : c'est lui qu'on mesure, sur chaque baisse d'au
/// moins une heure, en prenant la météo relevée au même moment, puis la médiane de ces mesures.
/// Il donne une note de 1 à 5 et le temps pour perdre 1 °C à n'importe quelle température dehors.
library;

import 'analysis.dart' show maxGap;
import 'reading.dart';

/// Écart minimal dedans moins dehors pour qu'une baisse dise quelque chose de la pièce.
const heatKeepingMinGap = 3.0;

/// Baisses mesurées nécessaires avant de donner une note.
const heatKeepingMinSpans = 3;

/// Bornes de la note, en heures de constante de temps : sous 15 h la pièce lâche vite sa chaleur
/// (1/5), au-delà de 120 h elle la garde très bien (5/5).
const heatKeepingSteps = [15.0, 30.0, 60.0, 120.0];

class HeatKeeping {
  const HeatKeeping({required this.tauHours, required this.spans});

  /// Constante de temps de la pièce, en heures.
  final double tauHours;

  /// Nombre de baisses qui ont servi à la mesure.
  final int spans;

  /// Note de 1 (perd vite) à 5 (garde bien).
  int get score => 1 + heatKeepingSteps.where((pStep) => tauHours >= pStep).length;

  /// Temps pour perdre 1 °C avec [pInside] dedans et [pOutside] dehors ; null quand il ne fait pas
  /// plus froid dehors (la pièce ne se refroidit pas).
  Duration? timeToLoseOne(double pInside, double pOutside) {
    final vGap = pInside - pOutside;
    if (vGap <= 0) {
      return null;
    }

    return Duration(minutes: (tauHours / vGap * 60).round());
  }
}

/// Température dehors la plus proche de [pAt], à moins de 3 heures ; null sinon.
double? outdoorAt(List<Reading> pOutdoor, DateTime pAt) {
  Reading? vBest;
  for (final vReading in pOutdoor) {
    final vGap = vReading.at.difference(pAt).abs();
    if (vGap <= const Duration(hours: 3) &&
        (vBest == null || vGap < vBest.at.difference(pAt).abs())) {
      vBest = vReading;
    }
  }

  return vBest?.temp;
}

/// Mesure la tenue en chaleur sur les baisses des relevés de la pièce, avec la météo relevée au
/// même moment ; null sans assez de baisses mesurables.
HeatKeeping? heatKeeping(List<Reading> pRoom, List<Reading> pOutdoor) {
  final vTaus = <double>[];
  void measure(int pStart, int pEnd) {
    final vFirst = pRoom[pStart];
    final vLast = pRoom[pEnd];
    final vHours = vLast.at.difference(vFirst.at).inMinutes / 60;
    final vFall = vFirst.temp - vLast.temp;
    if (vHours < 1 || vFall < 0.3) {
      return;
    }
    final vMiddle = vFirst.at.add(vLast.at.difference(vFirst.at) ~/ 2);
    final vOutside = outdoorAt(pOutdoor, vMiddle);
    if (vOutside == null) {
      return;
    }
    final vGap = (vFirst.temp + vLast.temp) / 2 - vOutside;
    if (vGap < heatKeepingMinGap) {
      return;
    }
    vTaus.add(vGap / (vFall / vHours));
  }

  var vStart = 0;
  for (var vIndex = 1; vIndex < pRoom.length; vIndex++) {
    final vBreak =
        pRoom[vIndex].at.difference(pRoom[vIndex - 1].at) > maxGap ||
        pRoom[vIndex].temp > pRoom[vIndex - 1].temp;
    if (vBreak) {
      measure(vStart, vIndex - 1);
      vStart = vIndex;
    }
  }
  if (pRoom.isNotEmpty) {
    measure(vStart, pRoom.length - 1);
  }
  if (vTaus.length < heatKeepingMinSpans) {
    return null;
  }
  vTaus.sort();

  return HeatKeeping(tauHours: vTaus[vTaus.length ~/ 2], spans: vTaus.length);
}
