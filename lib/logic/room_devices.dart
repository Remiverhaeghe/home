/// Appareils d'une pièce pour sa fiche : ceux posés sur le plan dans la pièce, puis ceux que
/// l'appli sait déjà y ranger (la clim dont le capteur lié est dans la pièce).
library;

import 'house_plan.dart';
import 'plan_devices.dart';

/// Capteurs, clims, poêle et relais de la pièce [pRoom], une fois chacun. Les appareils posés sur le plan passent d'abord, dans l'ordre du plan.
List<PlanDeviceInfo> roomDevices(HousePlan pPlan, List<PlanDeviceInfo> pInfos, String pRoom) {
  final rResult = <PlanDeviceInfo>[];
  bool seen(PlanDeviceInfo pInfo) =>
      rResult.any((pSeen) => pSeen.kind == pInfo.kind && pSeen.ref == pInfo.ref);
  void add(PlanDeviceInfo? pInfo) {
    if (pInfo != null && !seen(pInfo)) {
      rResult.add(pInfo);
    }
  }

  for (final vDevice in pPlan.devicesIn(pRoom)) {
    add(infoOf(pInfos, vDevice));
  }
  for (final vInfo in pInfos) {
    if (vInfo.room == pRoom) {
      add(vInfo);
    }
  }

  return rResult;
}
