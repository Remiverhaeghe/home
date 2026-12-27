import 'dart:async';

import '../background/notify/alert_notifier.dart';
import '../ble/tp357_link.dart';
import '../logic/fire_and_log.dart';
import '../logic/onecta.dart';
import '../logic/probes.dart';
import '../net/gateway_link.dart';
import '../storage/background_files.dart';
import '../storage/detail_log.dart';
import '../storage/gateway_store.dart';
import '../storage/native_inbox.dart';
import 'ac_controller.dart';
import 'exchange_reader.dart';
import 'gateway_sync.dart';
import 'native_actions.dart';
import 'onecta_controller.dart';
import 'pellet_controller.dart';
import 'plan_controller.dart';
import 'probe_refresh.dart';
import 'sensors_controller.dart';

/// Ce que l'appli fait à l'ouverture et à chaque retour au premier plan : ranger les relevés pris en
/// arrière-plan, relire le dossier d'échange, appliquer les demandes du widget, relever les capteurs
/// et les sondes des clims. Aucune de ces tâches ne lève : un échec est noté dans le journal.
class AppResumeTasks {
  const AppResumeTasks({
    required this.sensors,
    this.files,
    this.nativeInbox,
    this.plan,
    this.ac,
    this.onecta,
    this.notifier,
    this.detailLog,
    this.link,
    this.gatewayLink,
  });

  final SensorsController sensors;
  final BackgroundFiles? files;
  final NativeInbox? nativeInbox;
  final PlanController? plan;
  final AcController? ac;
  final OnectaController? onecta;
  final AlertNotifier? notifier;
  final DetailLog? detailLog;

  /// Lien Bluetooth des capteurs ; le vrai quand il n'est pas fourni (les tests en donnent un faux).
  final Tp357Link? link;

  /// Lien vers la passerelle de la maison ; le vrai quand il n'est pas fourni.
  final GatewayLink? gatewayLink;

  /// Retour dans l'appli : tout, sans attendre.
  void onResume() {
    syncPending();
    fireAndLog('dossier d\'échange', readExchange());
    fireAndLog('actions du widget', applyNative(DateTime.now()));
    fireAndLog('reprise', refreshSensors());
    fireAndLog(
      'sondes des clims',
      refreshProbes(pOnecta: onecta, pNow: DateTime.now()).then((_) => sensors.reloadProbes()),
    );
    fireAndLog('passerelle', syncFromGateway());
  }

  /// Reprend les relevés de la passerelle de la maison, puis les range dans les courbes.
  Future<void> syncFromGateway() async {
    final vFiles = files;
    if (vFiles == null) {
      return;
    }
    final vTaken = await syncGateway(
      pStore: FileGatewayStore.inFolder(vFiles.folder),
      pLink: gatewayLink ?? HttpGatewayLink(detail: detailLog),
      pFiles: vFiles,
      pKnown: {for (final vSensor in sensors.sensors) vSensor.name},
      pNow: DateTime.now(),
      pDetail: detailLog,
    );
    if ((vTaken ?? 0) > 0) {
      await sensors.syncHistory(vFiles.takeHistory);
    }
  }

  /// Range les relevés et l'historique pris par le service d'arrière-plan.
  void syncPending() {
    final vFiles = files;
    if (vFiles != null) {
      unawaited(sensors.syncPending(vFiles.takePending));
      unawaited(sensors.syncHistory(vFiles.takeHistory));
    }
  }

  /// Applique les demandes faites depuis l'extérieur de l'appli : absent, retour, éteindre les clims,
  /// rappel d'aération.
  Future<void> applyNative(DateTime pNow) async {
    final vInbox = nativeInbox;
    final vPlan = plan;
    if (vInbox == null || vPlan == null) {
      return;
    }
    try {
      await applyNativeActions(
        pInbox: vInbox,
        pPlan: vPlan,
        pNow: pNow,
        pOnecta: onecta,
        pFiles: files,
      );
    } on Object catch (pError, pStack) {
      noteQuietFailure('actions du widget', pError, pStack);
      // Une demande perdue ne doit jamais gêner l'appli
    }
  }

  /// Relit le dossier d'échange (relevés et alertes d'un téléphone relais) quand l'utilisateur l'a
  /// voulu. La lecture note elle-même ses échecs.
  Future<void> readExchange() async {
    final vFiles = files;
    if (vFiles == null || !await vFiles.exchangeReadEnabled()) {
      return;
    }
    try {
      await readExchangeFolder(
        pFiles: vFiles,
        pSensors: sensors,
        pNow: DateTime.now(),
        pNotifier: notifier,
        pDetail: detailLog,
      );
    } on Object catch (pError, pStack) {
      noteQuietFailure('dossier d\'échange', pError, pStack);
      // Le dossier d'échange ne doit jamais gêner l'appli
    }
  }

  /// Relève les capteurs à portée si la dernière relève date. Seulement quand des capteurs sont
  /// suivis en arrière-plan : l'accord Bluetooth est alors déjà donné.
  Future<void> refreshSensors() async {
    final vFiles = files;
    if (vFiles == null || (await vFiles.loadFollowed()).isEmpty) {
      return;
    }
    try {
      await sensors.refreshIfStale(
        link ?? BleTp357Link(),
        DateTime.now(),
        pDetail: detailLog,
        pRoundRunning: () => vFiles.roundRunning(DateTime.now()),
        pHold: () => vFiles.markBluetoothBusy(DateTime.now()),
        pRelease: vFiles.clearBluetoothBusy,
      );
    } on Object catch (pError, pStack) {
      noteQuietFailure('relève au premier plan', pError, pStack);
      // Bluetooth coupé : la relève manuelle reste possible
    }
  }

  /// Bouton de l'accueil : relit les sondes des clims et, si la dernière relève date, les capteurs.
  Future<void> refreshNow() async {
    await Future.wait([
      refreshProbes(pOnecta: onecta, pAc: ac, pNow: DateTime.now(), pForce: true),
      refreshSensors(),
    ]);
    await sensors.reloadProbes();
  }
}

/// Nom affiché de chaque sonde de clim ou de poêle, par identifiant de sonde.
Map<String, String> probeNamesOf({
  AcController? pAc,
  OnectaController? pOnecta,
  PelletController? pPellet,
}) => {
  for (final vUnit in pAc?.units ?? const []) acProbeId(vUnit.host): vUnit.name,
  for (final vClim in pOnecta?.clims ?? const <OnectaClim>[]) onectaProbeId(vClim.key): vClim.name,
  if (pPellet?.stove != null) stoveProbeId: pPellet!.stove!.name,
};
