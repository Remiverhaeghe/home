import '../logic/onecta.dart';
import '../logic/probes.dart';
import '../storage/probe_store.dart';
import 'ac_controller.dart';
import 'pellet_controller.dart';

/// Range dans le journal la température lue par chaque clim et par le poêle au dernier
/// rafraîchissement. À appeler une fois les états à jour. Renvoie le nombre de relevés ajoutés.
Future<int> recordProbes({
  required ProbeStore pStore,
  required AcController pAc,
  PelletController? pPellet,
  required DateTime pNow,
}) async {
  var vLog = await pStore.load();
  var vAdded = 0;
  void add(String pId, double? pTemp, [double? pHumidity]) {
    if (pTemp == null) {
      return;
    }
    final vNext = vLog.record(pId, pNow, pTemp, pHumidity: pHumidity);
    if (!identical(vNext, vLog)) {
      vLog = vNext;
      vAdded++;
    }
  }

  for (final vUnit in pAc.units) {
    final vSensors = pAc.statusOf(vUnit.host)?.state?.sensors;
    add(acProbeId(vUnit.host), vSensors?.indoorTemp, vSensors?.indoorHumidity);
  }
  add(stoveProbeId, pPellet?.state?.roomC);
  if (vAdded > 0) {
    await pStore.save(vLog);
  }

  return vAdded;
}

/// Range dans le journal la température de pièce lue par chaque clim du cloud Daikin. Renvoie le
/// nombre de relevés ajoutés ; les unités hors ligne ou sans mesure sont ignorées.
Future<int> recordOnectaProbes({
  required ProbeStore pStore,
  required List<OnectaClim> pClims,
  required DateTime pNow,
}) async {
  var vLog = await pStore.load();
  var vAdded = 0;
  for (final vClim in pClims) {
    final vTemp = vClim.online ? vClim.roomTemp : null;
    if (vTemp == null) {
      continue;
    }
    final vNext = vLog.record(onectaProbeId(vClim.key), pNow, vTemp);
    if (!identical(vNext, vLog)) {
      vLog = vNext;
      vAdded++;
    }
  }
  if (vAdded > 0) {
    await pStore.save(vLog);
  }

  return vAdded;
}
