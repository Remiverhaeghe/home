/// Ce que le plan montre d'un appareil : de quoi dessiner sa pastille et dire où il en est.
library;

import 'house_plan.dart';
import 'relay.dart';

/// État lisible d'un appareil, quelle que soit sa source (capteur, clim, poêle, relais).
class PlanDeviceInfo {
  const PlanDeviceInfo({
    required this.kind,
    required this.ref,
    required this.name,
    this.on,
    this.temp,
    this.humidity,
    this.target,
    this.relayKind,
  });

  final PlanDeviceKind kind;

  /// Identifiant de la source, le même que dans [PlacedDevice.ref].
  final String ref;
  final String name;

  /// Marche ou arrêt ; null pour un capteur ou quand l'état n'est pas connu.
  final bool? on;
  final double? temp;
  final double? humidity;

  /// Consigne en °C d'une clim ou du poêle.
  final double? target;

  /// Ce que commande un relais (garage, Velux), pour choisir l'icône.
  final RelayKind? relayKind;

  bool isSame(PlacedDevice pDevice) => pDevice.isSame(kind, ref);
}

/// Appareils connus qui ne sont pas encore posés sur le plan.
List<PlanDeviceInfo> unplacedDevices(HousePlan pPlan, List<PlanDeviceInfo> pInfos) => [
  for (final vInfo in pInfos)
    if (pPlan.deviceOf(vInfo.kind, vInfo.ref) == null) vInfo,
];

/// Description de l'appareil posé, retrouvée dans la liste des appareils connus ; null quand la
/// source n'existe plus (clim retirée, capteur supprimé).
PlanDeviceInfo? infoOf(List<PlanDeviceInfo> pInfos, PlacedDevice pDevice) {
  for (final vInfo in pInfos) {
    if (vInfo.isSame(pDevice)) {
      return vInfo;
    }
  }

  return null;
}
