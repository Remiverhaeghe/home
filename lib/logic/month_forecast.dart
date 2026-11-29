/// Dépense de chauffage estimée à la fin du mois, au rythme déjà observé. Une projection brute : le
/// froid de la fin du mois ne se devine pas, et le texte le dit sous cinq jours de recul.
library;

/// Jours écoulés minimum pour que la projection soit donnée sans réserve.
const forecastReliableDays = 5.0;

class MonthForecast {
  const MonthForecast({
    required this.spent,
    required this.projected,
    required this.daysElapsed,
    required this.daysInMonth,
  });

  /// Dépense du début du mois à maintenant.
  final double spent;

  /// Dépense estimée au dernier jour du mois.
  final double projected;

  /// Jours écoulés depuis le 1er, avec la fraction du jour en cours (au moins un jour).
  final double daysElapsed;
  final int daysInMonth;

  bool get reliable => daysElapsed >= forecastReliableDays;
}

/// Projette la dépense du mois de [pNow] à partir de ce que la clim [pClim] et le poêle [pStove]
/// ont déjà coûté depuis le 1er. Une valeur nulle (prix ou puissance manquants) n'entre pas dans la
/// somme ; sans aucune valeur, pas de projection.
MonthForecast? monthForecast({
  required double? pClim,
  required double? pStove,
  required DateTime pNow,
}) {
  if (pClim == null && pStove == null) {
    return null;
  }
  final vSpent = (pClim ?? 0) + (pStove ?? 0);
  final vDaysInMonth = DateTime(pNow.year, pNow.month + 1, 0).day;
  final vElapsed = (pNow.day - 1 + (pNow.hour * 60 + pNow.minute) / 1440).clamp(
    1.0,
    vDaysInMonth.toDouble(),
  );

  return MonthForecast(
    spent: vSpent,
    projected: vSpent / vElapsed * vDaysInMonth,
    daysElapsed: vElapsed,
    daysInMonth: vDaysInMonth,
  );
}
