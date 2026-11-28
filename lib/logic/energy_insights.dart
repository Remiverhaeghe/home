/// Lectures du chauffage qui croisent coûts, pièces et sondes : coût par pièce, bilan de saison,
/// prix comparé du kWh, consigne du poêle et préchauffage. Rien n'est inventé : sans la donnée
/// donnée par l'utilisateur, le résultat est null.
library;

import 'ac_units.dart';
import 'heating_costs.dart';
import 'house.dart';
import 'insights.dart';
import 'pellet.dart';
import 'pellet_runs.dart';

/// Énergie tirée d'un kg de pellets, en kWh : un repère courant, à ajuster selon le sac.
const pelletKwhPerKg = 4.8;

/// Coût des clims sur [pDays] jours, regroupé par pièce du capteur auquel chaque clim est liée. Les
/// clims sans capteur ou sans pièce vont sous la clé vide. Les clims dont le coût est inconnu
/// (puissance ou prix manquant) sont laissées de côté.
Map<String, double> costByRoom({
  required List<AcUnit> pUnits,
  required AcRuns pRuns,
  required House pHouse,
  required int pDays,
  required DateTime pNow,
}) {
  final rByRoom = <String, double>{};
  for (final vUnit in pUnits) {
    final vCost = pRuns.costOver(vUnit.host, pDays, pNow);
    if (vCost == null) {
      continue;
    }
    final vSensor = vUnit.sensorName;
    final vRoom = vSensor == null ? '' : pHouse.placeOf(vSensor).room.trim();
    rByRoom[vRoom] = (rByRoom[vRoom] ?? 0) + vCost;
  }

  return rByRoom;
}

/// Bilan depuis le début de la saison de chauffe (1er octobre), dans la limite des jours gardés.
class SeasonReport {
  const SeasonReport({
    required this.days,
    required this.truncated,
    required this.climHours,
    required this.stoveHours,
    this.cost,
  });

  /// Jours couverts par le bilan.
  final int days;

  /// Vrai quand la saison commence avant les [keptRunDays] jours gardés : le bilan est partiel.
  final bool truncated;
  final double climHours;
  final double stoveHours;

  /// Coût des clims et du poêle réunis, null s'il manque un prix ou une puissance.
  final double? cost;
}

DateTime seasonStart(DateTime pNow) =>
    DateTime(pNow.month >= 10 ? pNow.year : pNow.year - 1, 10, 1);

SeasonReport seasonReport({
  required List<AcUnit> pUnits,
  required AcRuns pRuns,
  PelletRuns? pPellet,
  required DateTime pNow,
}) {
  final vSince = pNow.difference(seasonStart(pNow)).inDays + 1;
  final vDays = vSince > keptRunDays ? keptRunDays : vSince;
  final vHosts = [for (final vUnit in pUnits) vUnit.host];
  var vClimHours = 0.0;
  for (final vHost in vHosts) {
    vClimHours += pRuns.logOf(vHost).hoursOver(vDays, pNow);
  }
  final vStoveHours = pPellet?.hoursOver(vDays, pNow) ?? 0;
  final vClimCost = vHosts.isEmpty ? 0.0 : pRuns.totalCost(vHosts, vDays, pNow);
  final vStoveCost = pPellet == null || vStoveHours == 0
      ? 0.0
      : pPellet.costFor(pPellet.kgFor(vStoveHours));
  final vCost = vClimCost == null || vStoveCost == null ? null : vClimCost + vStoveCost;

  return SeasonReport(
    days: vDays,
    truncated: vSince > keptRunDays,
    climHours: vClimHours,
    stoveHours: vStoveHours,
    cost: vCost,
  );
}

/// Prix d'un kWh de chaleur par les pellets et par l'électricité.
class FuelPrices {
  const FuelPrices({required this.pellet, required this.electric});

  final double pellet;
  final double electric;
}

/// Compare les deux énergies au prix du kWh brut ; null s'il manque le prix du sac ou celui du kWh.
/// Une clim rend plus d'un kWh de chaleur par kWh électrique : le chiffre électrique est donc un
/// plafond.
FuelPrices? fuelPrices(PelletRuns pPellet, AcRuns pAc) {
  final vBag = pPellet.bagPrice;
  final vKwh = pAc.pricePerKwh;
  if (vBag == null || vKwh == null || pPellet.bagKg <= 0) {
    return null;
  }

  return FuelPrices(pellet: vBag / pPellet.bagKg / pelletKwhPerKg, electric: vKwh);
}

/// Consigne conseillée au poêle quand sa sonde, chauffée par lui, lit au moins [stoveProbeGap]
/// au-dessus de la pièce : il coupe trop tôt. Renvoie la consigne relevée de la moitié de l'écart,
/// au demi-degré, dans les bornes du poêle ; null sans écart.
const stoveProbeGap = 2.0;

double? stoveTargetAdvice({
  required double pTarget,
  required double pProbeTemp,
  required double pRoomMean,
}) {
  final vGap = pProbeTemp - pRoomMean;
  if (vGap < stoveProbeGap) {
    return null;
  }
  final vRaised = ((pTarget + vGap / 2) * 2).round() / 2;

  return pelletClampTarget(vRaised);
}

/// Avance à prendre pour gagner [pRise] °C, d'après le temps de chauffe mesuré pour
/// [heatingRise] °C ; arrondie aux 5 minutes supérieures, au plus [preheatMax].
const preheatMax = Duration(hours: 3);

Duration? preheatLead(HeatingTime? pTime, double pRise) {
  if (pTime == null || pRise <= 0) {
    return null;
  }
  final vMinutes = pTime.median.inMinutes * pRise / heatingRise;
  final vRounded = (vMinutes / 5).ceil() * 5;
  final vLead = Duration(minutes: vRounded);

  return vLead > preheatMax ? preheatMax : vLead;
}
