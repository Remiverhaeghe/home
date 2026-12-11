/// Pastilles d'alerte posées sur les pièces du plan : une pièce qui gèle ou dont la fenêtre est
/// ouverte se voit au coup d'œil, sans lire la liste des alertes.
library;

import 'alerts.dart';
import 'house_plan.dart';
import 'outdoor_now.dart';

/// Ce que la pastille d'une pièce signale. L'ordre est celui de la gravité : un Velux ouvert sous la
/// pluie passe avant le gel, et le gel avant la fenêtre ouverte.
enum PlanBadge { veluxRain, frost, windowOpen }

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

/// Vrai quand il pleut, bruine ou orage dehors, ou que de la pluie est mesurée.
bool isRaining(OutdoorNow? pConditions) {
  if (pConditions == null) {
    return false;
  }

  return const {SkyKind.rain, SkyKind.drizzle, SkyKind.thunder}.contains(pConditions.sky) ||
      (pConditions.rainMm ?? 0) > 0;
}

/// Pièces du plan où un Velux est estimé ouvert alors qu'il pleut. [pOpenVelux] donne le nom des
/// boutons Velux estimés ouverts (position confirmée ou estimée, pas douteuse) ; chacun compte pour
/// la pièce où il est posé sur le plan. Sans pluie, rien.
Set<String> veluxRainRooms({
  required HousePlan pPlan,
  required Set<String> pOpenVelux,
  required bool pRaining,
}) {
  if (!pRaining) {
    return {};
  }

  return {
    for (final vDevice in pPlan.devices)
      if (vDevice.kind == PlanDeviceKind.relay && pOpenVelux.contains(vDevice.ref))
        ?pPlan.roomAt(vDevice.floor, vDevice.x, vDevice.y)?.name,
  };
}

/// Ajoute aux pastilles [pBadges] celle du Velux ouvert sous la pluie pour les pièces [pRooms] ; elle
/// remplace une pastille moins grave.
Map<String, PlanBadge> withVeluxRain(Map<String, PlanBadge> pBadges, Set<String> pRooms) => {
  ...pBadges,
  for (final vRoom in pRooms) vRoom: PlanBadge.veluxRain,
};
