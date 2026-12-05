/// Les foyers du champ de chaleur : le poêle allumé et les clims qui soufflent, à leur place sur
/// le plan. Une clim qui chauffe ajoute une bosse, une clim qui rafraîchit la creuse.
library;

import 'heat_field.dart';
import 'house_plan.dart';
import 'plan_devices.dart';

/// Degrés ajoutés au pied du poêle allumé, et étalement de sa bosse en millimètres.
const stoveHeatBoost = 3.2;
const stoveHeatRadius = 1700;

/// Étalement du souffle d'une clim, en millimètres.
const climHeatRadius = 1400;

/// Part de l'écart entre consigne et pièce qui devient bosse, plafonnée à [climHeatLimit] degrés.
const climHeatShare = 0.6;
const climHeatLimit = 2.0;

/// En dessous de cet écart, une clim ne change rien d'assez visible pour être dessinée.
const climHeatMin = 0.3;

/// Foyers d'un étage d'après l'état des appareils posés. `pRoomTemps` donne la température de
/// chaque pièce, par nom : sans elle, le sens du souffle d'une clim est inconnu et elle est ignorée.
List<HeatSource> heatSourcesOf({
  required HousePlan plan,
  required int floor,
  required List<PlanDeviceInfo> infos,
  required Map<String, double> roomTemps,
}) {
  final rSources = <HeatSource>[];
  for (final vDevice in plan.devices) {
    if (vDevice.floor != floor || vDevice.kind == PlanDeviceKind.sensor) {
      continue;
    }
    final vInfo = infoOf(infos, vDevice);
    if (vInfo == null || vInfo.on != true) {
      continue;
    }
    if (vDevice.kind == PlanDeviceKind.stove) {
      rSources.add(
        HeatSource(x: vDevice.x, y: vDevice.y, boost: stoveHeatBoost, radius: stoveHeatRadius),
      );
    } else if (vDevice.kind == PlanDeviceKind.clim || vDevice.kind == PlanDeviceKind.onecta) {
      final vRoom = plan.roomOf(vDevice);
      final vTemp = vRoom == null ? null : roomTemps[vRoom.name];
      final vTarget = vInfo.target;
      if (vTemp == null || vTarget == null) {
        continue;
      }
      final vBoost = ((vTarget - vTemp) * climHeatShare).clamp(-climHeatLimit, climHeatLimit);
      if (vBoost.abs() >= climHeatMin) {
        rSources.add(
          HeatSource(x: vDevice.x, y: vDevice.y, boost: vBoost, radius: climHeatRadius),
        );
      }
    }
  }

  return rSources;
}
