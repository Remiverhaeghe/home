import '../background/notify/alert_delivery.dart';
import '../background/notify/alert_notifier.dart';
import '../logic/alerts.dart';
import '../logic/house.dart';
import '../logic/plan_scenes.dart';
import '../logic/sensor_drift.dart';
import '../storage/background_files.dart';
import '../storage/clim_timer_store.dart';
import '../storage/probe_store.dart';
import '../storage/scene_runs_store.dart';
import 'ac_controller.dart';
import 'clim_timer_runner.dart';
import 'house_controller.dart';
import 'house_plan_controller.dart';
import 'onecta_controller.dart';
import 'pellet_controller.dart';
import 'plan_controller.dart';
import 'probe_recorder.dart';
import 'relay_controller.dart';
import 'scene_scheduler.dart';
import '../logic/fire_and_log.dart';

/// Un tour du plan, tel que l'appli le joue à intervalle régulier : relit les climatisations,
/// applique le plan, joue les scènes et les programmations arrivées à échéance, puis remet les
/// alertes. Sorti de l'écran pour pouvoir se tester sans widget.
class AppPlanRunner {
  AppPlanRunner({
    required this.ac,
    required this.plan,
    required this.applyNativeActions,
    required this.runRoomScene,
    this.files,
    this.houseController,
    this.housePlan,
    this.pellet,
    this.onecta,
    this.relays,
    this.notifier,
    this.probes,
    this.sceneRuns,
    this.climTimers,
    this.climTimerRuns,
  });

  final AcController ac;
  final PlanController plan;
  final Future<void> Function(DateTime pNow) applyNativeActions;
  final Future<int> Function(String pRoom, PlanScene pScene) runRoomScene;
  final BackgroundFiles? files;
  final HouseController? houseController;
  final HousePlanController? housePlan;
  final PelletController? pellet;
  final OnectaController? onecta;
  final RelayController? relays;
  final AlertNotifier? notifier;
  final ProbeStore? probes;
  final SceneRunsStore? sceneRuns;
  final ClimTimerStore? climTimers;
  final SceneRunsStore? climTimerRuns;

  /// Relit les climatisations puis applique le plan.
  Future<void> run(DateTime pNow) async {
    await applyNativeActions(pNow);
    // Le service d'arrière-plan s'efface tant que l'appli se signale
    await files?.markAppOpen(pNow);
    final vFiles = files;
    if (vFiles != null) {
      plan.watched = {for (final vDevice in await vFiles.loadFollowed()) vDevice.name};
    }
    final vHouse = houseController?.house;
    if (vHouse != null) {
      plan.outdoor = {
        for (final vEntry in vHouse.places.entries)
          if (vEntry.value.outdoor) vEntry.key,
      };
      plan.limits = sensorLimits(vHouse);
      plan.sensorRoomOf = sensorRooms(vHouse);
    }
    final vPellet = pellet;
    if (vPellet != null) {
      plan.stoveRunning = await vPellet.refreshAndStopIfAway(plan.vacation, pNow);
    }
    await ac.refresh();
    final vProbes = probes;
    if (vProbes != null) {
      await recordProbes(pStore: vProbes, pAc: ac, pPellet: vPellet, pNow: pNow);
    }
    final vFresh = await plan.tick(pNow);
    final vOnecta = onecta;
    if (vOnecta != null && vProbes != null) {
      await plan.tickOnecta(pNow, vOnecta, vProbes);
    }
    await _runDueScenes(pNow);
    await _runDueClimTimers(pNow);
    final vRelayAlerts =
        await relays?.handleAway(pAway: plan.vacation?.isActiveAt(pNow) ?? false) ??
        const <SensorAlert>[];
    final vAlerts = [...vFresh, ...vRelayAlerts];
    final vNotifier = notifier;
    if (vFiles != null && vNotifier != null) {
      await deliverAlerts(pFiles: vFiles, pNotifier: vNotifier, pAlerts: vAlerts, pNow: pNow);
    } else {
      await vNotifier?.show(vAlerts);
    }
  }

  /// Joue les scènes à heure fixe arrivées à échéance ; une scène perdue ne doit pas gêner le plan.
  Future<void> _runDueScenes(DateTime pNow) async {
    final vStore = sceneRuns;
    final vPlan = housePlan?.plan;
    if (vStore == null || vPlan == null) {
      return;
    }
    try {
      await runDueScenes(pPlan: vPlan, pStore: vStore, pNow: pNow, pRun: runRoomScene);
    } on Object catch (pError, pStack) {
      noteQuietFailure('plan : programmation à rejouer', pError, pStack);
      // Rejouée au tour suivant si elle n'a pas été notée
    }
  }

  /// Joue les programmations horaires des clims arrivées à échéance ; une qui échoue ne gêne pas le plan.
  Future<void> _runDueClimTimers(DateTime pNow) async {
    final vStore = climTimers;
    final vRuns = climTimerRuns;
    if (vStore == null || vRuns == null) {
      return;
    }
    try {
      await runDueClimTimers(
        pTimers: await vStore.load(),
        pRuns: vRuns,
        pNow: pNow,
        pRun: (pTimer) => applyClimTimer(pTimer, ac: ac, onecta: onecta),
      );
    } on Object catch (pError, pStack) {
      noteQuietFailure('plan : programmation notée', pError, pStack);
      // Notée avant d'être jouée : pas rejouée en boucle
    }
  }
}
