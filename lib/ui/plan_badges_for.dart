import '../logic/house.dart';
import '../logic/house_plan.dart';
import '../logic/outdoor_now.dart';
import '../logic/plan_badges.dart';
import '../logic/reading.dart';
import '../logic/relay.dart';
import '../logic/relay_state.dart';
import '../logic/rooms.dart';
import '../logic/sensor_drift.dart';
import '../state/relay_controller.dart';
import 'dashboard_extra_blocks.dart';

/// Noms des boutons Velux estimés ouverts, avec une position sûre ou déduite de peu d'ordres.
Set<String> openVeluxNames(RelayController? pRelays) {
  if (pRelays == null) {
    return {};
  }

  return {
    for (final vButton in pRelays.buttons)
      if (vButton.kind == RelayKind.velux)
        if (pRelays.estimateOf(vButton) case final RelayEstimate vEstimate)
          if (vEstimate.position == RelayPosition.open &&
              vEstimate.confidence != RelayConfidence.doubtful)
            vButton.name,
  };
}

/// Pastilles du plan par pièce : gel, fenêtre ouverte, et Velux ouvert sous la pluie. Le même calcul
/// sert l'accueil et le plan complet.
Map<String, PlanBadge> planBadgesFor({
  required List<Sensor> pSensors,
  required House pHouse,
  required HousePlan? pPlan,
  required DateTime pNow,
  RelayController? pRelays,
  OutdoorNow? pConditions,
}) => withVeluxRain(
  planBadges(
    pAlerts: dashboardAlerts(pSensors, pHouse, pNow),
    pRooms: sensorRooms(pHouse),
    pPlanRooms: [for (final vRoom in pPlan?.rooms ?? const <PlanRoom>[]) vRoom.name],
  ),
  veluxRainRooms(
    pPlan: pPlan ?? const HousePlan(),
    pOpenVelux: openVeluxNames(pRelays),
    pRaining: isRaining(pConditions),
  ),
);
