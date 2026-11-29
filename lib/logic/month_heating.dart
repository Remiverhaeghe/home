/// Dépense de chauffage d'un mois passé, clim et poêle, à partir des heures de marche gardées.
/// L'appli ne garde que [keptRunDays] jours : un mois qui commence avant n'est pas chiffré, plutôt
/// qu'un chiffre trop bas.
library;

import 'heating_costs.dart';
import 'pellet_runs.dart';

class MonthHeating {
  const MonthHeating({this.clim, this.stove});

  /// Coût des clims du mois ; null quand il manque une puissance ou le prix du kWh.
  final double? clim;

  /// Coût du poêle du mois ; null sans poêle, sans débit ou sans prix du sac.
  final double? stove;

  double get total => (clim ?? 0) + (stove ?? 0);
}

/// Dépense du mois de [pMonth], ou null quand les jours gardés ne le couvrent pas en entier, quand
/// le mois n'est pas fini à [pNow], ou qu'aucun coût n'est calculable.
MonthHeating? monthHeating({
  required AcRuns pAc,
  required Iterable<String> pHosts,
  required PelletRuns? pPellet,
  required DateTime pMonth,
  required DateTime pNow,
}) {
  final vFrom = DateTime(pMonth.year, pMonth.month);
  final vTo = DateTime(pMonth.year, pMonth.month + 1);
  final vOldestKept = DateTime(pNow.year, pNow.month, pNow.day - (keptRunDays - 1));
  if (vFrom.isBefore(vOldestKept) || vTo.isAfter(DateTime(pNow.year, pNow.month, pNow.day))) {
    return null;
  }
  double? clim;
  if (pHosts.isNotEmpty) {
    var vSum = 0.0;
    for (final vHost in pHosts) {
      final vCost = pAc.costBetween(vHost, vFrom, vTo);
      if (vCost == null) {
        vSum = double.nan;
        break;
      }
      vSum += vCost;
    }
    clim = vSum.isNaN ? null : vSum;
  }
  double? vStove;
  if (pPellet != null) {
    vStove = pPellet.costFor(pPellet.kgFor(pPellet.hoursBetween(vFrom, vTo)));
  }
  if (clim == null && vStove == null) {
    return null;
  }

  return MonthHeating(clim: clim, stove: vStove);
}
