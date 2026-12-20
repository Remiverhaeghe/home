import 'dart:io';

import '../../logic/ac_units.dart';
import '../../logic/alerts.dart';
import '../../logic/clim_timers.dart';
import '../../logic/house.dart';
import '../../logic/pending_readings.dart';
import '../../logic/probes.dart';
import '../../net/daikin_link.dart';
import '../../net/onecta_link.dart';
import '../../net/pellet_link.dart';
import '../../net/relay_link.dart';
import '../../state/ac_controller.dart';
import '../../state/clim_timer_runner.dart';
import '../../state/command_log.dart';
import '../../state/onecta_controller.dart';
import '../../state/pellet_controller.dart';
import '../../state/native_actions.dart';
import '../../state/plan_controller.dart';
import '../../state/plan_devices.dart';
import '../../state/scene_scheduler.dart';
import '../../state/probe_recorder.dart';
import '../../state/relay_controller.dart';
import '../../state/sensors_controller.dart';
import '../../storage/ac_runs_store.dart';
import '../../storage/ac_store.dart';
import '../../storage/clim_timer_store.dart';
import '../../storage/background_files.dart';
import '../../storage/command_store.dart';
import '../../storage/detail_log.dart';
import '../../storage/file_sensor_store.dart';
import '../../storage/house_plan_store.dart';
import '../../storage/house_store.dart';
import '../../storage/native_inbox.dart';
import '../../storage/onecta_store.dart';
import '../../storage/pellet_runs_store.dart';
import '../../storage/pellet_store.dart';
import '../../storage/goal_store.dart';
import '../../storage/pause_store.dart';
import '../../storage/plan_store.dart';
import '../../storage/probe_store.dart';
import '../../storage/relay_store.dart';
import '../../storage/scene_runs_store.dart';
import '../../storage/sensor_store.dart';
import '../../logic/fire_and_log.dart';

/// Au-delà de ce délai sans signe de l'appli, le service applique le plan à sa place.
const appOpenWindow = Duration(minutes: 7);

/// Applique le plan depuis le service d'arrière-plan, appli fermée. Les capteurs sont ceux du
/// fichier de l'appli plus les relevés en attente, que l'appli rangera à sa prochaine ouverture.
/// Garde ses contrôleurs d'un tour à l'autre : les délais entre commandes et les alertes déjà
/// signalées se retiennent.
class PlanRunner {
  PlanRunner({
    required Directory pFolder,
    required DaikinLink pLink,
    PelletLink? pPelletLink,
    OnectaLink? pOnectaLink,
    RelayLink? pRelayLink,
  }) : _folder = pFolder,
       _files = BackgroundFiles(pFolder),
       _sensorFile = FileSensorStore(File('${pFolder.path}/capteurs.json')),
       _sensorStore = MemorySensorStore() {
    _sensors = SensorsController(_sensorStore);
    final vCommands = CommandLog(FileCommandStore(File('${pFolder.path}/commandes.json')));
    _ac = AcController(
      FileAcStore(File('${pFolder.path}/climatisations.json')),
      pLink,
      runsStore: FileAcRunsStore(File('${pFolder.path}/marche-clims.json')),
      detail: FileDetailLog(pFolder),
      commands: vCommands,
    );
    _plan = PlanController(
      FilePlanStore(pFolder),
      _ac,
      _sensors,
      goalStore: FileGoalStore(pFolder),
      pauseStore: FilePauseStore(pFolder),
    );
    if (pOnectaLink != null) {
      _onecta = OnectaController(
        FileOnectaStore(File('${pFolder.path}/onecta.json')),
        pOnectaLink,
        detail: FileDetailLog(pFolder),
        commands: vCommands,
        onRead: (pClims, pAt) async {
          await recordOnectaProbes(
            pStore: FileProbeStore(File('${pFolder.path}/sondes.json')),
            pClims: pClims,
            pNow: pAt,
          );
        },
        onState: (pClims, pAt) => _ac.recordCloud([
          for (final vClim in pClims)
            if (vClim.online) (AcUnit(name: vClim.name, host: onectaProbeId(vClim.key)), vClim.on),
        ], pAt),
      );
    }
    if (pRelayLink != null) {
      _relays = RelayController(
        FileRelayStore(File('${pFolder.path}/relais.json')),
        pRelayLink,
        detail: FileDetailLog(pFolder),
        commands: vCommands,
        stateStore: FileRelayStateStore(File('${pFolder.path}/relais-etat.json')),
      );
    }
    if (pPelletLink != null) {
      _pellet = PelletController(
        FilePelletStore(File('${pFolder.path}/poele.json')),
        pPelletLink,
        runsStore: FilePelletRunsStore(File('${pFolder.path}/marche-poele.json')),
        detail: FileDetailLog(pFolder),
        commands: vCommands,
      );
    }
  }

  final Directory _folder;
  final BackgroundFiles _files;
  final FileSensorStore _sensorFile;
  final MemorySensorStore _sensorStore;
  late final SensorsController _sensors;
  late final AcController _ac;
  late final PlanController _plan;
  PelletController? _pellet;
  RelayController? _relays;
  OnectaController? _onecta;

  /// Un tour : renvoie les alertes apparues, ou une liste vide quand l'appli est ouverte (c'est
  /// elle qui applique alors le plan).
  Future<List<SensorAlert>> run(DateTime pNow, {DetailLog? pDetail}) async {
    if (await _files.isAppOpen(pNow, appOpenWindow)) {
      await pDetail?.note('plan', 'appli ouverte : le plan reste à l\'appli');

      return [];
    }
    _sensorStore.saved = applyPending(await _sensorFile.load(), await _files.peekPending());
    await _sensors.load();
    await _ac.load();
    await _plan.load();
    await _onecta?.load();
    await applyNativeActions(
      pInbox: NativeInbox(_folder),
      pPlan: _plan,
      pNow: pNow,
      pOnecta: _onecta,
      pFiles: _files,
    );
    _plan.watched = {for (final vDevice in await _files.loadFollowed()) vDevice.name};
    final vHouse = await FileHouseStore(File('${_folder.path}/maison.json')).load();
    _plan.outdoor = {
      for (final vEntry in vHouse.places.entries)
        if (vEntry.value.outdoor) vEntry.key,
    };
    _plan.limits = sensorLimits(vHouse);
    final vPellet = _pellet;
    if (vPellet != null) {
      await vPellet.load();
      _plan.stoveRunning = await vPellet.refreshAndStopIfAway(_plan.vacation, pNow);
    }
    await _ac.refresh();
    final vOnecta = _onecta;
    if (vOnecta != null) {
      await vOnecta.load();
      final vPlanWatches = _plan.rooms.any((pRoom) => pRoom.acHost.startsWith('onecta:'));
      if (await vOnecta.refreshIfActive(pForPlan: vPlanWatches)) {
        await pDetail?.note('plan', 'clims Onecta relues en arrière-plan');
      }
    }
    final vProbes = FileProbeStore(File('${_folder.path}/sondes.json'));
    await recordProbes(pStore: vProbes, pAc: _ac, pPellet: _pellet, pNow: pNow);

    final vTickAlerts = await _plan.tick(pNow);
    if (vOnecta != null) {
      final vSent = await _plan.tickOnecta(pNow, vOnecta, vProbes);
      if (vSent > 0) {
        await pDetail?.note('plan', '$vSent commande(s) Onecta envoyée(s) par le plan');
      }
    }
    await _dueScenes(pNow, vHouse, pDetail);
    await _dueClimTimers(pNow, pDetail);
    final vRelays = _relays;
    final vRelayAlerts = vRelays == null ? const <SensorAlert>[] : await _awayRelays(vRelays, pNow);
    final vAlerts = [...vTickAlerts, ...vRelayAlerts];
    await pDetail?.note('plan', 'plan appliqué, ${vAlerts.length} alerte(s)');

    return vAlerts;
  }

  /// Pendant une absence, ferme les ouvertures demandées et signale les autres. Un échec ici ne doit
  /// jamais arrêter le plan.
  Future<List<SensorAlert>> _awayRelays(RelayController pRelays, DateTime pNow) async {
    try {
      await pRelays.load();

      return await pRelays.handleAway(pAway: _plan.vacation?.isActiveAt(pNow) ?? false);
    } on Object catch (pError, pStack) {
      noteQuietFailure('plan : lecture des programmations', pError, pStack);
      return const [];
    }
  }

  /// Joue les programmations horaires des clims arrivées à échéance. Le cloud est relu d'abord quand
  /// l'une d'elles vise une clim Onecta : sans état récent, la commande échouerait et serait perdue
  /// pour la journée. Un échec ici ne doit jamais arrêter le plan.
  Future<void> _dueClimTimers(DateTime pNow, DetailLog? pDetail) async {
    try {
      final vRuns = FileSceneRunsStore(File('${_folder.path}/programmations-faites.json'));
      final vTimers = await FileClimTimerStore(File('${_folder.path}/programmations.json')).load();
      final vDue = dueTimers(vTimers, pNow, await vRuns.load());
      final vOnecta = _onecta;
      if (vOnecta != null && vDue.any((pTimer) => pTimer.host.startsWith('onecta:'))) {
        await vOnecta.refreshClims(pForce: true);
      }
      final vResult = await runDueClimTimers(
        pTimers: vTimers,
        pRuns: vRuns,
        pNow: pNow,
        pRun: (pTimer) => applyClimTimer(pTimer, ac: _ac, onecta: vOnecta),
      );
      if (vResult.played > 0) {
        await pDetail?.note(
          'plan',
          '${vResult.played} programmation(s) horaire(s) jouée(s), ${vResult.failed} commande(s) échouée(s)',
        );
      }
    } on Object catch (pCaught) {
      await pDetail?.note('plan', 'programmations horaires en échec : ${pCaught.runtimeType}');
    }
  }

  /// Joue les scènes à heure fixe arrivées à échéance. Un échec ici ne doit jamais arrêter le plan.
  Future<void> _dueScenes(DateTime pNow, House pHouse, DetailLog? pDetail) async {
    try {
      final vPlan = await FileHousePlanStore(File('${_folder.path}/plan-maison.json')).load();
      if (vPlan == null) {
        return;
      }
      final vInfos = planDeviceInfos(
        sensors: _sensors.sensors,
        ac: _ac,
        onecta: _onecta,
        pellet: _pellet,
        house: pHouse,
      );
      final vCommands = PlanCommands(ac: _ac, onecta: _onecta, pellet: _pellet);
      final vResult = await runDueScenes(
        pPlan: vPlan,
        pStore: FileSceneRunsStore(File('${_folder.path}/scenes-heure.json')),
        pNow: pNow,
        pRun: (pRoom, pScene) => runRoomScene(vCommands, vPlan, vInfos, pRoom, pScene),
      );
      if (vResult.played > 0) {
        await pDetail?.note(
          'plan',
          '${vResult.played} scène(s) à heure fixe jouée(s), ${vResult.failed} commande(s) échouée(s)',
        );
      }
    } on Object catch (pCaught) {
      await pDetail?.note('plan', 'scènes à heure fixe en échec : ${pCaught.runtimeType}');
    }
  }
}
