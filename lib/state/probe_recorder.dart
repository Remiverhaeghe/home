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
  void add(String pId, double? pTemp) {
    if (pTemp == null) {
      return;
    }
    final vNext = vLog.record(pId, pNow, pTemp);
    if (!identical(vNext, vLog)) {
      vLog = vNext;
      vAdded++;
    }
  }

  for (final vUnit in pAc.units) {
    add(acProbeId(vUnit.host), pAc.statusOf(vUnit.host)?.state?.sensors.indoorTemp);
  }
  add(stoveProbeId, pPellet?.state?.roomC);
  if (vAdded > 0) {
    await pStore.save(vLog);
  }

  return vAdded;
}
