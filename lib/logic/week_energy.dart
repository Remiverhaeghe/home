/// Énergie de chauffage de la semaine, répartie entre les clims et le poêle à pellets, pour la roue
/// du bilan. Rien n'est inventé : sans puissance ni débit donnés, la part concernée est inconnue.
library;

import 'energy_insights.dart';
import 'heating_costs.dart';
import 'pellet_runs.dart';

class WeekEnergy {
  const WeekEnergy({this.climKwh, this.stoveKwh});

  /// Énergie des clims sur 7 jours, en kWh ; null si aucune clim n'a de puissance donnée.
  final double? climKwh;

  /// Énergie du poêle sur 7 jours, en kWh ; null sans débit de pellets donné.
  final double? stoveKwh;

  double get totalKwh => (climKwh ?? 0) + (stoveKwh ?? 0);

  /// Il y a de quoi tracer la roue : au moins une énergie connue et non nulle.
  bool get isKnown => totalKwh > 0;

  /// Part des clims dans le total (0 à 1) ; 0 sans énergie.
  double get climFraction => isKnown ? (climKwh ?? 0) / totalKwh : 0;
}

/// Énergie des 7 derniers jours (aujourd'hui compris) des clims [pHosts] et du poêle [pPellet].
WeekEnergy weekEnergyOf({
  required AcRuns pRuns,
  required List<String> pHosts,
  PelletRuns? pPellet,
  required DateTime pNow,
}) {
  double? vClim;
  for (final vHost in pHosts) {
    final vKwh = pRuns.kwhOver(vHost, 7, pNow);
    if (vKwh != null) {
      vClim = (vClim ?? 0) + vKwh;
    }
  }
  final vKg = pPellet?.kgFor(pPellet.hoursOver(7, pNow));

  return WeekEnergy(climKwh: vClim, stoveKwh: vKg == null ? null : vKg * pelletKwhPerKg);
}
