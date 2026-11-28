/// Lectures de coût qui comparent les heures de marche à elles-mêmes : dérive de la semaine,
/// gain possible en heures creuses, projection de fin de mois. Des repères tirés des relevés,
/// jamais des mesures.
library;

import 'heating_costs.dart';

/// Écart au-delà duquel la marche de la semaine est jugée anormale.
const driftAlertShare = 0.3;

/// Sous cette marche moyenne par semaine (en heures), l'écart en pourcentage ne veut rien dire.
const driftMinWeekHours = 2.0;

/// Marche des 7 derniers jours comparée à la moyenne hebdomadaire des 21 jours d'avant, en part
/// (0,25 = 25 % de plus). Null si l'historique est trop court ou la marche habituelle trop faible.
double? runDrift(RunLog pLog, DateTime pNow) {
  if (pLog.minutesByDay.length < 21) {
    return null;
  }
  final vBefore = (pLog.hoursOver(28, pNow) - pLog.hoursOver(7, pNow)) / 3;
  if (vBefore < driftMinWeekHours) {
    return null;
  }

  return (pLog.hoursOver(7, pNow) - vBefore) / vBefore;
}

bool isDriftAlert(double pDrift) => pDrift.abs() >= driftAlertShare;

/// Gain maximal en euros si toute la marche des [pDays] derniers jours tombée en heures pleines
/// passait en heures creuses : un plafond, puisque le chauffage ne se décale pas toujours. Null sans
/// plage, prix creux, prix normal ou puissance, ou si les heures creuses ne sont pas moins chères.
double? offPeakShiftSaving(AcRuns pRuns, String pHost, int pDays, DateTime pNow) {
  final vKw = pRuns.kwByHost[pHost];
  final vPrice = pRuns.pricePerKwh;
  final vCheap = pRuns.offPeakPrice;
  if (pRuns.offPeak == null ||
      vKw == null ||
      vPrice == null ||
      vCheap == null ||
      vCheap >= vPrice) {
    return null;
  }
  final vLog = pRuns.logOf(pHost);
  final vPeakHours = vLog.hoursOver(pDays, pNow) - vLog.offPeakHoursOver(pDays, pNow);

  return vPeakHours * vKw * (vPrice - vCheap);
}

/// Dépense de fin de mois si le rythme des jours écoulés se poursuit ; null le premier du mois
/// (aucun jour écoulé) ou sans dépense.
double? monthProjection(double pSpentThisMonth, DateTime pNow) {
  if (pSpentThisMonth <= 0) {
    return null;
  }
  final vDaysInMonth = DateTime(pNow.year, pNow.month + 1, 0).day;

  return pSpentThisMonth / pNow.day * vDaysInMonth;
}
