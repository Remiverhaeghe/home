/// Fin de mois : ce qu'il reste à dépenser pour tenir le budget, et les jours sans lecture de
/// chauffage qui rendent une estimation incomplète.
library;

import 'heating_costs.dart';

/// Où en est le mois par rapport au budget.
class MonthEnd {
  const MonthEnd({
    required this.spent,
    required this.budget,
    required this.daysLeft,
    required this.perDayLeft,
    required this.projected,
  });

  final double spent;
  final double budget;

  /// Jours restants, aujourd'hui compris.
  final int daysLeft;

  /// Ce qu'on peut encore dépenser par jour pour finir dans le budget ; 0 s'il est dépassé.
  final double perDayLeft;

  /// Dépense du mois si le rythme des jours écoulés continue.
  final double projected;

  bool get over => spent > budget;

  /// Économie à faire sur le reste du mois pour finir dans le budget au rythme actuel.
  double get toSave => projected > budget ? projected - budget : 0;
}

int daysInMonth(DateTime pDay) => DateTime(pDay.year, pDay.month + 1, 0).day;

/// Situation du mois en cours à [pNow], avec la dépense [pSpent] déjà faite ; null sans budget ou
/// sans dépense calculable.
MonthEnd? monthEnd({required double? pSpent, required double? pBudget, required DateTime pNow}) {
  if (pSpent == null || pBudget == null || pBudget <= 0) {
    return null;
  }
  final vTotalDays = daysInMonth(pNow);
  final vElapsed = pNow.day;
  final vLeft = vTotalDays - vElapsed + 1;
  final vRemaining = pBudget - pSpent;

  return MonthEnd(
    spent: pSpent,
    budget: pBudget,
    daysLeft: vLeft,
    perDayLeft: vRemaining <= 0 ? 0 : vRemaining / vLeft,
    projected: pSpent / vElapsed * vTotalDays,
  );
}

/// Au-delà de cette durée sans lecture, la marche d'une clim n'est plus suivie.
const staleRunAfter = Duration(hours: 12);

/// Adresses dont la dernière lecture de marche date de plus de [staleRunAfter] : tant que l'appli
/// et le service ne relisent pas la clim, ses heures de marche et son coût sont sous-estimés. Une
/// clim jamais lue n'y est pas : elle n'a rien à reprendre.
List<String> staleRunHosts(Map<String, RunLog> pLogs, DateTime pNow) => [
  for (final vEntry in pLogs.entries)
    if (vEntry.value.lastAt != null && pNow.difference(vEntry.value.lastAt!) > staleRunAfter)
      vEntry.key,
];
