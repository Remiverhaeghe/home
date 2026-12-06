/// Pastilles d'alerte posées sur les pièces du plan : une pièce qui gèle ou dont la fenêtre est
/// ouverte se voit au coup d'œil, sans lire la liste des alertes.
library;

import 'alerts.dart';

/// Ce que la pastille d'une pièce signale. L'ordre est celui de la gravité : le gel passe avant la
/// fenêtre ouverte.
enum PlanBadge { frost, windowOpen }

/// Pastille de chaque pièce du plan qui en a une, par nom de pièce tel qu'écrit dans le plan.
/// [pRooms] donne la pièce de chaque capteur, en minuscules (voir `sensorRooms`) ; [pPlanRooms]
/// sont les noms de pièces du plan. Une alerte d'un capteur sans pièce, ou d'une pièce absente du
/// plan, ne donne rien. Une pièce avec deux alertes garde la plus grave.
Map<String, PlanBadge> planBadges({
  required List<SensorAlert> pAlerts,
  required Map<String, String> pRooms,
  required Iterable<String> pPlanRooms,
}) {
  final vByLowerName = {for (final vName in pPlanRooms) vName.toLowerCase(): vName};
  final rBadges = <String, PlanBadge>{};
  for (final vAlert in pAlerts) {
    final vBadge = switch (vAlert.kind) {
      AlertKind.frost => PlanBadge.frost,
      AlertKind.window || AlertKind.windowLeftOpen => PlanBadge.windowOpen,
      _ => null,
    };
    final vRoom = vByLowerName[pRooms[vAlert.sensorName]];
    if (vBadge == null || vRoom == null) {
      continue;
    }
    final vCurrent = rBadges[vRoom];
    if (vCurrent == null || vBadge.index < vCurrent.index) {
      rBadges[vRoom] = vBadge;
    }
  }

  return rBadges;
}
