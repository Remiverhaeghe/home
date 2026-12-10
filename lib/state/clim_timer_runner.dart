import '../logic/clim_timers.dart';
import '../logic/daikin.dart';
import '../logic/onecta.dart';
import '../storage/scene_runs_store.dart';
import 'ac_controller.dart';
import 'onecta_controller.dart';

OnectaMode onectaModeFor(DaikinMode pMode) => switch (pMode) {
  DaikinMode.auto => OnectaMode.auto,
  DaikinMode.dry => OnectaMode.dry,
  DaikinMode.cool => OnectaMode.cooling,
  DaikinMode.heat => OnectaMode.heating,
  DaikinMode.fan => OnectaMode.fanOnly,
};

/// Joue une programmation sur sa clim : marche, mode puis consigne, ou arrêt. Compte comme un geste
/// manuel : le plan laisse ensuite la clim tranquille pendant la pause habituelle, au lieu de la
/// remettre à l'état qu'il juge conforme. Faux quand la clim est inconnue, hors ligne ou refuse.
Future<bool> applyClimTimer(ClimTimer pTimer, {AcController? ac, OnectaController? onecta}) async {
  if (pTimer.host.startsWith('onecta:')) {
    final vKey = pTimer.host.substring('onecta:'.length);
    final vClim = onecta?.clims.where((pClim) => pClim.key == vKey).firstOrNull;
    if (onecta == null || vClim == null || !vClim.online) {
      return false;
    }

    return await onecta.apply(
          vClim,
          pOn: pTimer.on,
          pMode: pTimer.on ? onectaModeFor(pTimer.mode ?? DaikinMode.heat) : null,
          pSetpoint: pTimer.setpoint,
          pWhy: timerWhy(pTimer),
        ) !=
        null;
  }
  if (ac == null || ac.controls[pTimer.host] == null) {
    return false;
  }
  if (!await ac.setPower(pTimer.host, pOn: pTimer.on)) {
    return false;
  }
  if (!pTimer.on) {
    return true;
  }
  if (!await ac.setMode(pTimer.host, pTimer.mode ?? DaikinMode.heat)) {
    return false;
  }

  return pTimer.setpoint == null || await ac.setSetpoint(pTimer.host, pTimer.setpoint!);
}

/// Joue les programmations arrivées à échéance. Chacune est notée avant d'être jouée : une commande
/// qui échoue n'est pas rejouée en boucle à chaque tour. Renvoie le nombre de programmations jouées
/// et le nombre de commandes échouées.
Future<({int failed, int played})> runDueClimTimers({
  required List<ClimTimer> pTimers,
  required SceneRunsStore pRuns,
  required DateTime pNow,
  required Future<bool> Function(ClimTimer pTimer) pRun,
}) async {
  var vRuns = await pRuns.load();
  final vDue = dueTimers(pTimers, pNow, vRuns);
  var rFailed = 0;
  for (final vTimer in vDue) {
    vRuns = markTimerRan(vRuns, vTimer, pNow);
    await pRuns.save(vRuns);
    if (!await pRun(vTimer)) {
      rFailed++;
    }
  }

  return (failed: rFailed, played: vDue.length);
}
