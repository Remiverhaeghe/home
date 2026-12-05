/// Montées en température mesurées dans une pièce et heure de lancement du chauffage pour atteindre
/// une température choisie à une heure choisie. L'estimation ne s'appuie que sur des montées déjà
/// vues qui ont atteint ce niveau : sans elles, aucune heure n'est inventée.
library;

import 'analysis.dart' show maxGap;
import 'reading.dart';

/// Gain minimal d'une montée retenue, en °C.
const heatRunMinGain = 1.0;

/// Durée minimale d'une montée retenue.
const heatRunMinDuration = Duration(minutes: 20);

/// Vitesse minimale d'une montée retenue, en °C par heure : en dessous, c'est le soleil ou la
/// maison qui se réchauffe, pas le chauffage.
const heatRunMinRate = 0.5;

/// Recul toléré entre deux relevés au sein d'une même montée, en °C.
const heatRunSlack = 0.2;

/// Marge sous la cible pour qu'une montée compte comme l'ayant atteinte, en °C.
const heatReachSlack = 0.3;

/// Écart toléré entre la température de départ d'une montée et celle de la pièce, en °C.
const heatStartSlack = 1.0;

/// Nombre de montées utiles pour avancer une heure.
const heatRunsNeeded = 2;

/// Avance maximale annoncée.
const heatLeadMax = Duration(hours: 6);

/// Une montée : du point bas au point haut, sans trou dans les relevés.
class HeatRun {
  const HeatRun({
    required this.startAt,
    required this.endAt,
    required this.startTemp,
    required this.endTemp,
  });

  final DateTime startAt;
  final DateTime endAt;
  final double startTemp;
  final double endTemp;

  double get gain => endTemp - startTemp;

  Duration get duration => endAt.difference(startAt);

  /// Vitesse moyenne, en °C par heure.
  double get ratePerHour => gain / (duration.inSeconds / 3600);
}

/// Les montées d'une série de relevés, de la plus ancienne à la plus récente.
List<HeatRun> heatRuns(List<Reading> pReadings) {
  final rRuns = <HeatRun>[];
  if (pReadings.isEmpty) {
    return rRuns;
  }
  var vLow = 0;
  var vHigh = 0;

  void close() {
    final vRun = HeatRun(
      startAt: pReadings[vLow].at,
      endAt: pReadings[vHigh].at,
      startTemp: pReadings[vLow].temp,
      endTemp: pReadings[vHigh].temp,
    );
    if (vRun.gain >= heatRunMinGain &&
        vRun.duration >= heatRunMinDuration &&
        vRun.ratePerHour >= heatRunMinRate) {
      rRuns.add(vRun);
    }
  }

  for (var vIndex = 1; vIndex < pReadings.length; vIndex++) {
    final vCurrent = pReadings[vIndex];
    final vGap = vCurrent.at.difference(pReadings[vIndex - 1].at) > maxGap;
    if (vGap || vCurrent.temp < pReadings[vHigh].temp - heatRunSlack) {
      close();
      vLow = vIndex;
      vHigh = vIndex;
    } else if (vHigh == vLow && vCurrent.temp < pReadings[vLow].temp) {
      vLow = vIndex;
      vHigh = vIndex;
    } else if (vCurrent.temp > pReadings[vHigh].temp) {
      vHigh = vIndex;
    }
  }
  close();

  return rRuns;
}

/// Pourquoi une estimation manque.
enum HeatReason { ok, notEnoughRuns, neverReached }

/// Avance à prendre pour passer de [from] à [target], et ce sur quoi elle repose.
class HeatEstimate {
  const HeatEstimate({required this.reason, this.lead, this.runs = 0, this.ratePerHour});

  final HeatReason reason;

  /// Durée de chauffe, null quand l'estimation manque.
  final Duration? lead;

  /// Nombre de montées mesurées qui servent à l'estimation.
  final int runs;

  /// Vitesse médiane de ces montées, en °C par heure.
  final double? ratePerHour;
}

/// Durée pour passer de [pFrom] à [pTarget] : gain divisé par la vitesse médiane des montées parties
/// d'une température voisine qui ont atteint la cible, arrondie aux 5 minutes supérieures.
HeatEstimate heatEstimate({
  required List<HeatRun> pRuns,
  required double pFrom,
  required double pTarget,
}) {
  if (pTarget <= pFrom) {
    return const HeatEstimate(reason: HeatReason.ok, lead: Duration.zero);
  }
  if (pRuns.length < heatRunsNeeded) {
    return const HeatEstimate(reason: HeatReason.notEnoughRuns);
  }
  final vUseful = [
    for (final vRun in pRuns)
      if (vRun.startTemp <= pFrom + heatStartSlack && vRun.endTemp >= pTarget - heatReachSlack)
        vRun.ratePerHour,
  ]..sort();
  if (vUseful.length < heatRunsNeeded) {
    return const HeatEstimate(reason: HeatReason.neverReached);
  }
  final vRate = vUseful[vUseful.length ~/ 2];
  final vMinutes = (pTarget - pFrom) / vRate * 60;
  final vLead = Duration(minutes: (vMinutes / 5).ceil() * 5);

  return HeatEstimate(
    reason: HeatReason.ok,
    lead: vLead > heatLeadMax ? heatLeadMax : vLead,
    runs: vUseful.length,
    ratePerHour: vRate,
  );
}
