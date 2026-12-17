/// Ce que le plan montre d'un appareil : de quoi dessiner sa pastille et dire où il en est.
library;

import 'house_plan.dart';
import 'relay.dart';
import 'temp_origin.dart';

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
    this.room,
    this.tempSource,
    this.tempModel,
    this.tempAt,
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

  /// Pièce où l'appli sait déjà ranger l'appareil (emplacement du capteur, ou du capteur lié à la
  /// clim) ; null quand elle ne le sait pas.
  final String? room;

  /// D'où vient [temp] : capteur, sonde de la clim ou poêle ; null sans température.
  final TempSource? tempSource;

  /// Modèle du capteur qui a mesuré [temp] (« TP357S ») ; null quand le nom ne le dit pas.
  final String? tempModel;

  /// Heure de la mesure de [temp] ; null quand elle n'est pas connue.
  final DateTime? tempAt;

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

/// Clims (locales ou Onecta) dont l'état est connu : les seules qu'une commande de groupe règle.
List<PlanDeviceInfo> climsOf(List<PlanDeviceInfo> pInfos) => [
  for (final vInfo in pInfos)
    if ((vInfo.kind == PlanDeviceKind.clim || vInfo.kind == PlanDeviceKind.onecta) &&
        vInfo.on != null)
      vInfo,
];

/// Appareils qu'un « tout éteindre » arrête : les clims et le poêle, quand ils fonctionnent.
List<PlanDeviceInfo> runningHeaters(List<PlanDeviceInfo> pInfos) => [
  for (final vInfo in pInfos)
    if (vInfo.on == true &&
        (vInfo.kind == PlanDeviceKind.clim ||
            vInfo.kind == PlanDeviceKind.onecta ||
            vInfo.kind == PlanDeviceKind.stove))
      vInfo,
];

/// Consigne moyenne des clims qui en ont une, arrondie au demi-degré ; null s'il n'y en a pas.
double? averageTarget(List<PlanDeviceInfo> pInfos) {
  final vTargets = [
    for (final vInfo in climsOf(pInfos))
      if (vInfo.target != null) vInfo.target!,
  ];
  if (vTargets.isEmpty) {
    return null;
  }

  return (vTargets.reduce((pA, pB) => pA + pB) / vTargets.length * 2).round() / 2;
}

/// Température de chaque pièce du plan : moyenne des capteurs (et des relevés de clim Onecta)
/// posés dedans. Une pièce sans mesure n'y figure pas.
Map<String, double> roomTemperatures(HousePlan pPlan, List<PlanDeviceInfo> pInfos) =>
    _roomAverage(pPlan, pInfos, (pInfo) => pInfo.temp);

/// Humidité de chaque pièce du plan : moyenne des capteurs et des relevés Onecta posés dedans.
Map<String, double> roomHumidities(HousePlan pPlan, List<PlanDeviceInfo> pInfos) =>
    _roomAverage(pPlan, pInfos, (pInfo) => pInfo.humidity);

Map<String, double> _roomAverage(
  HousePlan pPlan,
  List<PlanDeviceInfo> pInfos,
  double? Function(PlanDeviceInfo pInfo) pPick,
) {
  final vSums = <String, List<double>>{};
  for (final vDevice in pPlan.devices) {
    final vRoom = pPlan.roomOf(vDevice);
    final vInfo = infoOf(pInfos, vDevice);
    final vValue = vInfo == null ? null : pPick(vInfo);
    if (vRoom == null ||
        vValue == null ||
        (vDevice.kind != PlanDeviceKind.sensor && vDevice.kind != PlanDeviceKind.onecta)) {
      continue;
    }
    vSums.putIfAbsent(vRoom.name, () => []).add(vValue);
  }

  return {
    for (final vEntry in vSums.entries)
      vEntry.key: vEntry.value.reduce((pA, pB) => pA + pB) / vEntry.value.length,
  };
}

/// Appareils pas encore posés que l'appli range déjà dans la pièce donnée, à la casse près.
List<PlanDeviceInfo> unplacedFor(HousePlan pPlan, List<PlanDeviceInfo> pInfos, String pRoom) {
  final vKey = pRoom.trim().toLowerCase();

  return [
    for (final vInfo in unplacedDevices(pPlan, pInfos))
      if (vInfo.room?.trim().toLowerCase() == vKey) vInfo,
  ];
}
