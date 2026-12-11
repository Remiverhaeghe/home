/// Coût de chauffage mois par mois, pièce par pièce, d'après les heures de marche des climatisations
/// et ce que l'utilisateur a donné (puissance, prix du kWh). Sans puissance ni prix, aucun mois.
library;

import 'heating_costs.dart';

/// Un mois de dépense : le premier jour du mois, et le coût de chaque clim.
typedef MonthCost = ({DateTime month, Map<String, double> byHost, double total});

/// Les [pMonths] derniers mois, du plus ancien au plus récent, mois en cours compris. Un mois sans
/// aucune dépense est gardé (barre vide) tant qu'un mois plus récent en a une ; avant la première
/// dépense, les mois sont omis.
List<MonthCost> monthlyCosts(
  AcRuns pRuns,
  Iterable<String> pHosts,
  DateTime pNow, {
  int pMonths = 6,
}) {
  final rMonths = <MonthCost>[];
  for (var vBack = pMonths - 1; vBack >= 0; vBack--) {
    final vFrom = DateTime(pNow.year, pNow.month - vBack);
    final vTo = DateTime(pNow.year, pNow.month - vBack + 1);
    final vByHost = <String, double>{};
    for (final vHost in pHosts) {
      final vCost = pRuns.costBetween(vHost, vFrom, vTo);
      if (vCost != null) {
        vByHost[vHost] = vCost;
      }
    }
    final vTotal = vByHost.values.fold<double>(0, (pSum, pCost) => pSum + pCost);
    if (rMonths.isEmpty && vTotal <= 0) {
      continue;
    }
    rMonths.add((month: vFrom, byHost: vByHost, total: vTotal));
  }

  return rMonths;
}
