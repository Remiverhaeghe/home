import 'insights.dart';
import 'open_window.dart';
import 'reading.dart';

/// Température en dessous de laquelle une pièce est dite froide quand aucune consigne n'est connue.
const coldBelow = 19.0;

/// Au-delà, un relevé n'est plus un état de la pièce.
const coldMaxAge = Duration(hours: 1);

/// Écart avec l'extérieur sous lequel la pièce ne se distingue plus du dehors.
const coldOutdoorGap = 8.0;

/// Temps de chauffe médian au-delà duquel la pièce est dite lente à monter.
const slowHeatingMinutes = 90;

/// Ce qui explique une pièce froide, du plus direct au plus structurel.
enum ColdCause { windowOpen, outdoorCold, coolsFast, slowHeating }

/// Une cause trouvée et la mesure qui la fonde (chute en °C, température extérieure, °C par
/// heure ou minutes de chauffe selon la cause).
class ColdFinding {
  const ColdFinding(this.cause, this.value);

  final ColdCause cause;
  final double value;
}

/// Causes de la fraîcheur d'une pièce à [pNow], d'après ses relevés, ceux du dehors et la vitesse
/// de refroidissement moyenne de la maison ([pHouseRate], °C par heure). Liste vide quand la pièce
/// n'est pas froide ou que son dernier relevé est trop ancien : rien n'est deviné sans mesure.
List<ColdFinding> whyCold({
  required List<Reading> pReadings,
  required DateTime pNow,
  List<Reading> pOutdoor = const [],
  double? pHouseRate,
  double pColdBelow = coldBelow,
}) {
  if (pReadings.isEmpty) {
    return const [];
  }
  final vLast = pReadings.last;
  if (pNow.difference(vLast.at) > coldMaxAge || vLast.temp >= pColdBelow) {
    return const [];
  }
  final rFound = <ColdFinding>[];
  final vOpen = openWindows(pReadings, pNow).where((pWindow) => pWindow.ongoing);
  if (vOpen.isNotEmpty) {
    rFound.add(ColdFinding(ColdCause.windowOpen, vOpen.first.drop));
  }
  if (pOutdoor.isNotEmpty &&
      pNow.difference(pOutdoor.last.at) <= coldMaxAge &&
      vLast.temp - pOutdoor.last.temp < coldOutdoorGap) {
    rFound.add(ColdFinding(ColdCause.outdoorCold, pOutdoor.last.temp));
  }
  final vRate = coolingRate(pReadings);
  if (vRate != null && pHouseRate != null && vRate >= pHouseRate * 1.5) {
    rFound.add(ColdFinding(ColdCause.coolsFast, vRate));
  }
  final vHeating = heatingTime(pReadings);
  if (vHeating != null && vHeating.median.inMinutes >= slowHeatingMinutes) {
    rFound.add(ColdFinding(ColdCause.slowHeating, vHeating.median.inMinutes.toDouble()));
  }

  return rFound;
}
