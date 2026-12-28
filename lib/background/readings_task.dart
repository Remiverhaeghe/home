import 'dart:async';
import 'dart:io';

import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:path_provider/path_provider.dart';

import '../ble/tp357_link.dart';
import '../logic/alert_texts.dart';
import '../logic/alerts.dart';
import '../logic/error_log.dart';
import '../logic/first_within.dart';
import '../logic/history_schedule.dart';
import '../logic/link_stuck.dart';
import '../logic/low_battery.dart';
import '../logic/pending_readings.dart';
import '../logic/read_effort.dart';
import '../net/gateway_link.dart';
import '../state/gateway_sync.dart';
import '../storage/gateway_store.dart';
import '../logic/read_health.dart';
import '../logic/read_outage.dart';
import '../logic/reading.dart';
import '../logic/round_trace.dart';
import '../net/daikin_link.dart';
import '../net/onecta_link.dart';
import '../net/pc_link.dart';
import '../net/pellet_link.dart';
import '../net/relay_link.dart';
import '../storage/background_files.dart';
import '../storage/detail_log.dart';
import '../storage/error_log_store.dart';
import '../storage/file_sensor_store.dart';
import '../storage/response_log.dart';
import '../storage/round_trace_log.dart';
import 'notify/alert_delivery.dart';
import 'notify/alert_notifier.dart';
import 'runners/archive_runner.dart';
import 'background_units.dart';
import 'runners/day_summary_runner.dart';
import 'runners/exchange_runner.dart';
import 'runners/history_runner.dart';
import 'notify/notification_actions.dart';
import 'runners/pc_nightly_runner.dart';
import 'runners/plan_runner.dart';
import 'runners/quota_runner.dart';
import 'runners/reports_runner.dart';
import 'widget_writer.dart';
import '../logic/error_kind.dart';
import '../logic/fire_and_log.dart';

/// Point d'entrée du service, appelé dans son propre processus Dart.
@pragma('vm:entry-point')
void readingsTaskStart() {
  FlutterForegroundTask.setTaskHandler(ReadingsTaskHandler());
}

/// À chaque tour, se connecte à chaque capteur suivi, attend sa première mesure, l'ajoute au
/// fichier des relevés en attente et se déconnecte. Une connexion courte laisse le capteur libre
/// pour l'appli du fabricant.
class ReadingsTaskHandler extends TaskHandler {
  static const _wait = Duration(seconds: 30);
  static const _tries = 2;

  /// Reprise rapide : une pause, puis un seul essai plus court, seulement si le tour est jeune.
  static const _quickRetryPause = Duration(seconds: 20);
  static const _quickRetryWait = Duration(seconds: 15);
  static const _quickRetryBudget = Duration(minutes: 3);

  /// Écoute des annonces des capteurs, pour le journal détaillé : au premier tour puis tous les
  /// [_listenEvery] tours, pour ne pas allonger chaque tour de quelques secondes.
  static const _listenEvery = 12;
  static const _listenFor = Duration(seconds: 5);
  var _roundsSinceListen = _listenEvery;

  /// Le tour précédent n'a lu aucun capteur : l'écoute de contrôle part sans attendre, pour savoir
  /// si le Bluetooth entend encore les capteurs (panne du téléphone) ou non (capteurs muets).
  var _lastRoundAllMissed = false;

  /// Tours lancés depuis le démarrage du service : choisit à tour de rôle le capteur essayé
  /// quand le téléphone semble loin de la maison.
  var _roundCount = 0;

  /// États de connexion remontés pendant le tour en cours, et tours bloqués d'affilée.
  var _connectionEvents = 0;
  var _stuckRounds = 0;

  final _link = BleTp357Link();
  var _busy = false;
  DateTime? _lastRound;
  final _misses = <String, int>{};

  /// Début de l'interruption en cours (tous les capteurs muets), tours d'interruption et dernière
  /// notification envoyée pour elle.
  DateTime? _outageSince;

  /// Absence à rattraper en fin de tour, posée quand les capteurs répondent de nouveau.
  Duration? _catchUp;
  var _outageRounds = 0;
  DateTime? _outageNotified;

  /// Dernière notification pour des capteurs isolés muets.
  DateTime? _silentNotified;
  DateTime? _lowBatteryNotified;

  /// Note un événement du service lui-même, avant tout tour : sans elle, un service qui ne tourne
  /// jamais ne laisse aucune trace.
  Future<void> _note(String pMessage) async {
    try {
      await FileDetailLog(await getApplicationDocumentsDirectory()).note('service', pMessage);
    } on Object {
      // Le journal ne doit jamais gêner le service
    }
  }

  @override
  Future<void> onStart(DateTime timestamp, TaskStarter starter) async {
    await _note('processus de relevé démarré (${starter.name}), version $appVersionFull');
    // Le service a son propre processus : ses erreurs rattrapées vont au même journal que l'appli
    final vErrors = FileErrorLogStore(
      File('${(await getApplicationDocumentsDirectory()).path}/journal-erreurs.txt'),
    );
    onFireFailure ??= (pContext, pError, pStack) =>
        unawaited(vErrors.append(errorEntry(DateTime.now(), '$pContext : $pError', pStack)));
    try {
      final vExempt = await FlutterForegroundTask.isIgnoringBatteryOptimizations;
      await _note('économie d\'énergie : ${vExempt ? 'appli exemptée' : 'appli non exemptée'}');
    } on Object {
      // Information de diagnostic seulement
    }
  }

  @override
  void onRepeatEvent(DateTime timestamp) {
    unawaited(_round().catchError((Object pError) => _note('tour en échec : $pError')));
  }

  @override
  Future<void> onDestroy(DateTime timestamp, bool isTimeout) =>
      _note('processus de relevé arrêté${isTimeout ? ' (délai dépassé)' : ''}');

  @override
  void onReceiveData(Object data) {}

  /// « Absent » et « Retour » dans la notification : la demande est notée, puis le plan la prend
  /// tout de suite au lieu d'attendre le prochain tour.
  @override
  void onNotificationButtonPressed(String id) {
    unawaited(_button(id).catchError((Object pError) => _note('bouton en échec : $pError')));
  }

  Future<void> _button(String pId) async {
    try {
      final vFolder = await getApplicationDocumentsDirectory();
      if (await postButtonAction(vFolder, pId, DateTime.now())) {
        final vDetail = FileDetailLog(vFolder);
        await vDetail.note('service', 'bouton « $pId » de la notification');
        await _plan(vFolder, vDetail);
      }
    } on Object catch (pCaught) {
      await _note('bouton « $pId » en échec : ${pCaught.runtimeType}');
    }
  }

  PlanRunner? _runner;
  final AlertNotifier _notifier = LocalAlertNotifier();

  /// Applique le plan de la maison, puis montre les nouvelles alertes dans la notification du
  /// service. Un échec ici ne doit jamais arrêter les relevés.
  Future<void> _plan(Directory pFolder, DetailLog pDetail) async {
    try {
      final vRunner = _runner ??= PlanRunner(
        pFolder: pFolder,
        pLink: HttpDaikinLink(detail: FileDetailLog(pFolder), responses: FileResponseLog(pFolder)),
        pPelletLink: HttpsPelletLink(
          detail: FileDetailLog(pFolder),
          responses: FileResponseLog(pFolder),
        ),
        pOnectaLink: HttpOnectaLink(detail: FileDetailLog(pFolder)),
        pRelayLink: HttpRelayLink(
          detail: FileDetailLog(pFolder),
          responses: FileResponseLog(pFolder),
        ),
      );
      final vAlerts = await vRunner.run(DateTime.now(), pDetail: pDetail);
      if (vAlerts.isNotEmpty) {
        await pDetail.note('plan', '${vAlerts.length} alerte(s) à signaler');
      }
      // Même sans alerte de capteur : un entretien échu doit être signalé
      final vAudible = await deliverAlerts(
        pFiles: BackgroundFiles(pFolder),
        pNotifier: _notifier,
        pAlerts: vAlerts,
        pNow: DateTime.now(),
      );
      if (vAudible.isNotEmpty) {
        final vUnits = await backgroundUnits(pFolder);
        await FlutterForegroundTask.updateService(
          notificationTitle: AlertTexts.of(vUnits.locale).serviceTitle,
          notificationText: alertSummary(vAudible, pUnits: vUnits),
          notificationButtons: serviceButtonsFor(AlertTexts.of(vUnits.locale)),
        );
      }
    } on Object catch (pCaught) {
      // Réseau de la maison indisponible, fichier en cours d'écriture : tour suivant
      await pDetail.note('plan', 'échec : ${pCaught.runtimeType}');
    }
  }

  /// Dernière erreur de chaque capteur, pour le journal quand le tour est définitivement manqué.
  final _lastError = <String, Object>{};

  /// Une mesure du capteur, avec [pTries] tentatives d'au plus [pWait] chacune. Renvoie true quand
  /// la mesure est arrivée ; un échec n'est compté qu'à la fin du tour, par [_giveUp].
  Future<bool> _tryRead(
    BackgroundFiles pFiles,
    FollowedDevice pDevice,
    int pRank,
    DetailLog pDetail, {
    int pTries = _tries,
    Duration pWait = _wait,
  }) async {
    for (var vTry = 0; vTry < pTries; vTry++) {
      try {
        final vStart = DateTime.now();
        _link.onTrace = (pStep) {
          if (isConnectionEvent(pStep)) {
            _connectionEvents++;
          }
          unawaited(pDetail.note('capteur $pRank ${pDevice.name}', pStep));
        };
        final vValue = await firstWithin(_link.live(pDevice.id), pWait);
        await pFiles.appendPending(
          pendingLine(
            pDevice.name,
            Reading(at: DateTime.now(), temp: vValue.temp, humidity: vValue.humidity),
          ),
        );
        await _recordHealth(pFiles, pDevice.name, pOk: true);
        final vAfter = _misses.remove(pDevice.id);
        _lastError.remove(pDevice.id);
        await pDetail.note(
          'capteur $pRank ${pDevice.name}',
          'mesure reçue en ${DateTime.now().difference(vStart).inSeconds} s '
              '(essai ${vTry + 1}${vAfter == null ? '' : ', après $vAfter tours manqués'})',
        );

        return true;
      } on Object catch (pCaught) {
        // Capteur hors de portée ou Bluetooth coupé : nouvelle tentative, puis reprise rapide
        _lastError[pDevice.id] = pCaught;
        await pDetail.note(
          'capteur $pRank ${pDevice.name}',
          'essai ${vTry + 1} sans mesure : ${errorKind(pCaught)}',
        );
      }
    }

    return false;
  }

  /// Le capteur n'a pas répondu de tout le tour : le tour est compté manqué ; le journal est écrit
  /// une seule fois pour tous les capteurs, en fin de tour (`_logMisses`).
  Future<void> _giveUp(BackgroundFiles pFiles, FollowedDevice pDevice) async {
    await _recordHealth(pFiles, pDevice.name, pOk: false);
    _misses[pDevice.id] = (_misses[pDevice.id] ?? 0) + 1;
  }

  /// Journal et notification de fin de tour : une ligne pour une interruption du relevé (tous les
  /// capteurs muets), une ligne pour les capteurs isolés, une ligne quand le relevé reprend.
  Future<void> _logMisses(
    Directory pFolder,
    BackgroundFiles pFiles,
    List<FollowedDevice> pDevices,
    List<int> pMissed,
    DateTime pNow,
  ) async {
    try {
      final vLog = FileErrorLogStore(File('${pFolder.path}/journal-erreurs.txt'));
      final vAll = pDevices.isNotEmpty && pMissed.length == pDevices.length;
      if (vAll) {
        // Aucun capteur n'a répondu : le tour ne compte pas contre la liaison de chacun
        try {
          await pFiles.saveHealth(
            (await pFiles.loadHealth()).markAway([
              for (final vDevice in pDevices) vDevice.name,
            ], pNow),
          );
        } on Object catch (pError, pStack) {
          noteQuietFailure('relevé : santé des capteurs', pError, pStack);
          // Fichier en cours d'écriture : le tour reste compté manqué
        }
        _outageSince ??= lastReadOk(await pFiles.loadHealth()) ?? pNow;
        _outageRounds++;
        final vFor = pNow.difference(_outageSince!);
        final vCause = readCause(
          pRadio: await _link.radioStatus(),
          pExempt: await FlutterForegroundTask.isIgnoringBatteryOptimizations,
        );
        if (shouldLogOutage(_outageRounds)) {
          await vLog.append(
            outageEntry(pNow, pFollowed: pDevices.length, pFor: vFor, pCause: vCause),
          );
        }
        if (outageNotifyDue(vFor, _outageNotified, pNow, pCause: vCause)) {
          final vNotice = outageNotice(
            vFor,
            vCause,
            pTexts: AlertTexts.of((await backgroundUnits(pFolder)).locale),
          );
          await _notifier.showSummary(vNotice.title, vNotice.body, pId: outageNotificationId);
          _outageNotified = pNow;
        }
        return;
      }
      if (_outageSince != null) {
        final vOutage = pNow.difference(_outageSince!);
        if (shouldLogResume(_outageRounds)) {
          await vLog.append(resumeEntry(pNow, vOutage));
        }
        if (catchUpDue(vOutage)) {
          // Le rattrapage se fait en fin de tour, après les relevés du moment
          _catchUp = vOutage;
        }
        _outageSince = null;
        _outageRounds = 0;
        _outageNotified = null;
      }
      await _notifySilent(pFiles, pDevices, pNow);
      await _notifyLowBattery(pFiles, pDevices, pNow);
      final vSilent = [
        for (final vRank in pMissed)
          if (shouldLogMiss(_misses[pDevices[vRank].id] ?? 0))
            (rank: vRank + 1, name: pDevices[vRank].name, misses: _misses[pDevices[vRank].id] ?? 0),
      ];
      if (vSilent.isNotEmpty) {
        await vLog.append(
          silentSensorsEntry(pNow, vSilent, _lastError[pDevices[pMissed.first].id] ?? 'inconnue'),
        );
      }
    } on Object {
      // Le journal ne doit jamais arrêter les relevés
    }
  }

  /// Prévient quand un ou plusieurs capteurs restent muets depuis des heures alors que d'autres
  /// répondent : le Bluetooth marche, c'est le capteur (pile, portée) qu'il faut regarder.
  Future<void> _notifySilent(
    BackgroundFiles pFiles,
    List<FollowedDevice> pDevices,
    DateTime pNow,
  ) async {
    final vSilent = silentSensors(await pFiles.loadHealth(), [
      for (final vDevice in pDevices) vDevice.name,
    ], pNow);
    if (vSilent.isEmpty) {
      _silentNotified = null;

      return;
    }
    if (_silentNotified != null && pNow.difference(_silentNotified!) < outageNotifyEvery) {
      return;
    }
    final vNotice = silentSensorsNotice(
      vSilent,
      pNow: pNow,
      pTexts: AlertTexts.of((await backgroundUnits(pFiles.folder)).locale),
    );
    await _notifier.showSummary(vNotice.title, vNotice.body, pId: silentSensorNotificationId);
    _silentNotified = pNow;
  }

  /// Prévient une fois par jour tant qu'un capteur suivi annonce une pile faible. Un échec ici ne
  /// doit jamais arrêter les relevés.
  Future<void> _notifyLowBattery(
    BackgroundFiles pFiles,
    List<FollowedDevice> pDevices,
    DateTime pNow,
  ) async {
    try {
      final vLow = lowBatterySensors(await pFiles.loadBatteries(), [
        for (final vDevice in pDevices) vDevice.name,
      ], pNow);
      if (vLow.isEmpty) {
        _lowBatteryNotified = null;

        return;
      }
      if (_lowBatteryNotified != null &&
          pNow.difference(_lowBatteryNotified!) < lowBatteryNotifyEvery) {
        return;
      }
      final vNotice = lowBatteryNotice(vLow);
      await _notifier.showSummary(vNotice.title, vNotice.body, pId: lowBatteryNotificationId);
      _lowBatteryNotified = pNow;
    } on Object catch (pError) {
      await _note('alerte de pile en échec : $pError');
    }
  }

  /// Note le tour dans la santé du relevé ; un échec ici ne doit jamais arrêter les relevés.
  Future<void> _recordHealth(BackgroundFiles pFiles, String pName, {required bool pOk}) async {
    try {
      final vHealth = await pFiles.loadHealth();
      await pFiles.saveHealth(vHealth.record(pName, DateTime.now(), pOk: pOk));
    } on Object catch (pError, pStack) {
      noteQuietFailure('relevé : fichier en cours d\'écriture', pError, pStack);
      // Fichier en cours d'écriture : le tour suivant le notera
    }
  }

  /// Résumé du matin ; un échec ici ne doit jamais arrêter les relevés.
  Future<void> _summary(Directory pFolder, DetailLog pDetail) async {
    try {
      await sendDaySummaryIfDue(pFolder: pFolder, pNow: DateTime.now(), pNotifier: _notifier);
    } on Object catch (pCaught) {
      // Fichier en cours d'écriture : tour suivant
      await pDetail.note('résumé', 'échec : ${pCaught.runtimeType}');
    }
  }

  /// Avis quand le quota du cloud Onecta approche ; un échec ici ne doit jamais arrêter les relevés.
  Future<void> _quota(Directory pFolder, DetailLog pDetail) async {
    try {
      await sendQuotaAlertIfDue(pFolder: pFolder, pNow: DateTime.now(), pNotifier: _notifier);
    } on Object catch (pCaught) {
      await pDetail.note('quota', 'échec : ${pCaught.runtimeType}');
    }
  }

  /// Rattrapage de l'historique après une absence d'une heure ou plus ; un échec ici ne doit
  /// jamais arrêter les relevés, mais il est noté.
  Future<void> _catchUpHistory(
    Directory pFolder,
    BackgroundFiles pFiles,
    List<FollowedDevice> pDevices,
    DetailLog pDetail,
  ) async {
    final vOutage = _catchUp;
    if (vOutage == null) {
      return;
    }
    _catchUp = null;
    final vNow = DateTime.now();
    final vLog = FileErrorLogStore(File('${pFolder.path}/journal-erreurs.txt'));
    try {
      await catchUpHistory(
        pFiles: pFiles,
        pLink: _link,
        pDevices: pDevices,
        pNow: vNow,
        pOutage: vOutage,
        pOutageText: outageDuration(vOutage),
        pStamp: logStamp(vNow),
        pNote: (pLine) => unawaited(pDetail.note('historique', pLine)),
        pLog: vLog.append,
      );
    } on Object catch (pCaught) {
      await pDetail.note('historique', 'rattrapage en échec : ${pCaught.runtimeType}');
    }
  }

  /// Récupération planifiée de l'historique des capteurs, le soir ; un échec ici ne doit jamais
  /// arrêter les relevés.
  Future<void> _history(
    BackgroundFiles pFiles,
    List<FollowedDevice> pDevices,
    DetailLog pDetail,
  ) async {
    try {
      await fetchHistoryIfDue(
        pFiles: pFiles,
        pLink: _link,
        pDevices: pDevices,
        pNow: DateTime.now(),
        pNote: (pLine) => unawaited(pDetail.note('historique', pLine)),
        pNotice: (pTitle, pBody) =>
            _notifier.showSummary(pTitle, pBody, pId: historyNotificationId),
      );
    } on Object catch (pCaught) {
      await pDetail.note('historique', 'échec : ${pCaught.runtimeType}');
    }
  }

  /// Bilans du soir et du lundi ; un échec ici ne doit jamais arrêter les relevés.
  Future<void> _reports(Directory pFolder, DetailLog pDetail) async {
    try {
      await sendReportsIfDue(pFolder: pFolder, pNow: DateTime.now(), pNotifier: _notifier);
    } on Object catch (pCaught) {
      await pDetail.note('bilans', 'échec : ${pCaught.runtimeType}');
    }
  }

  /// Les mesures bougent-elles vite en ce moment ? Un échec de lecture compte comme « non » : le
  /// relevé garde alors son rythme de nuit seulement la nuit.
  Future<bool> _isMoving(Directory pFolder, BackgroundFiles pFiles) async {
    try {
      return isMoving(
        applyPending(
          await FileSensorStore(File('${pFolder.path}/capteurs.json')).load(),
          await pFiles.peekPending(),
        ),
      );
    } on Object {
      return false;
    }
  }

  /// Archive hebdomadaire de la configuration et des relevés ; un échec ne doit rien arrêter.
  Future<void> _archive(Directory pFolder, DetailLog pDetail) async {
    try {
      if (await archiveIfDue(pFolder: pFolder, pNow: DateTime.now())) {
        await pDetail.note('archive', 'archive écrite');
      }
    } on Object catch (pCaught) {
      await pDetail.note('archive', 'échec : ${pCaught.runtimeType}');
    }
  }

  /// Met à jour le fichier du widget d'écran d'accueil. Un échec ne doit pas arrêter le relevé.
  Future<void> _widget(Directory pFolder, DetailLog pDetail) async {
    try {
      await writeHomeWidget(pFolder: pFolder, pNow: DateTime.now());
    } on Object catch (pCaught) {
      await pDetail.note('widget', 'échec : ${pCaught.runtimeType}');
    }
  }

  /// Dépose les relevés dans le dossier d'échange quand cet appareil est le relais. Un échec ne doit
  /// pas arrêter le relevé.
  Future<void> _exchange(Directory pFolder, DetailLog pDetail) async {
    try {
      await publishIfDue(pFolder: pFolder, pNow: DateTime.now(), pDetail: pDetail);
    } on Object catch (pCaught) {
      await pDetail.note('echange', 'échec : ${pCaught.runtimeType}');
    }
  }

  /// Dépose la sauvegarde et les journaux sur le PC une fois par nuit, si le pont l'autorise. Un
  /// échec ne doit pas arrêter le relevé.
  Future<void> _nightly(Directory pFolder, DetailLog pDetail) async {
    try {
      await sendNightlyIfDue(
        pFolder: pFolder,
        pNow: DateTime.now(),
        pLink: HttpPcLink(detail: pDetail),
        pNote: (pLine) => unawaited(pDetail.note('pont', pLine)),
      );
    } on Object catch (pCaught) {
      await pDetail.note('pont', 'échec : ${pCaught.runtimeType}');
    }
  }

  /// Reprend les relevés de la passerelle de la maison, quand elle est réglée ; ne lève jamais.
  Future<void> _gateway(
    Directory pFolder,
    BackgroundFiles pFiles,
    List<FollowedDevice> pDevices,
    DetailLog pDetail,
  ) async {
    await syncGateway(
      pStore: FileGatewayStore.inFolder(pFolder),
      pLink: HttpGatewayLink(detail: pDetail),
      pFiles: pFiles,
      pKnown: {for (final vDevice in pDevices) vDevice.name},
      pNow: DateTime.now(),
      pDetail: pDetail,
    );
  }

  /// Écoute les annonces des capteurs et en note le contenu brut : c'est ce qui dira si la mesure ou
  /// la pile y figurent, donc si une lecture sans connexion est possible.
  /// Renvoie le nombre de capteurs entendus, null sans écoute ce tour-ci ou si elle a échoué.
  Future<int?> _listen(DetailLog pDetail, int pExpected) async {
    if (_roundsSinceListen < _listenEvery && !_lastRoundAllMissed) {
      _roundsSinceListen++;
      return null;
    }
    _roundsSinceListen = 1;
    _link.onTrace = (pStep) => unawaited(pDetail.note('annonces', pStep));
    try {
      final vSeen = await collectWithin(_link.scan(), _listenFor, pMax: pExpected);
      await pDetail.note(
        'annonces',
        '${vSeen.length} capteur(s) entendu(s) sur $pExpected suivi(s)',
      );

      return vSeen.length;
    } on Object catch (pCaught) {
      await pDetail.note('annonces', 'écoute impossible : ${pCaught.runtimeType}');

      return null;
    }
  }

  /// Compte les tours où aucune connexion ne remonte d'état et remet la liaison Bluetooth à zéro
  /// après [stuckRoundsBeforeReset] tours de suite.
  Future<void> _watchLink(DetailLog pDetail, int pExpected, int pMissed) async {
    final vStuck = tourLooksStuck(
      pExpected: pExpected,
      pMissed: pMissed,
      pConnectionEvents: _connectionEvents,
    );
    _stuckRounds = vStuck ? _stuckRounds + 1 : 0;
    if (_stuckRounds < stuckRoundsBeforeReset) {
      return;
    }
    _stuckRounds = 0;
    await pDetail.note(
      'tour',
      'liaison Bluetooth bloquée (aucun état de connexion sur $stuckRoundsBeforeReset tours) : remise à zéro',
    );
    await _link.reset();
    try {
      final vFiles = BackgroundFiles(await getApplicationDocumentsDirectory());
      await vFiles.saveHealth((await vFiles.loadHealth()).recordReset(DateTime.now()));
    } on Object {
      // Le compteur ne doit jamais gêner les relevés
    }
  }

  /// État de l'économie de batterie, null quand Android ne le donne pas.
  Future<bool?> _batteryExempt() async {
    try {
      return await FlutterForegroundTask.isIgnoringBatteryOptimizations;
    } on Object {
      return null;
    }
  }

  /// Une ligne par tour dans la trace gardée plusieurs jours : le journal détaillé n'en garde que
  /// quelques heures. Ne doit jamais gêner un tour.
  Future<void> _traceRound(Directory pFolder, RoundTrace pTrace) async {
    try {
      await FileRoundTraceLog(pFolder).record(pTrace);
    } on Object {
      // La trace est un confort
    }
  }

  Future<void> _round() async {
    // Un tour long ne doit pas se superposer au suivant
    if (_busy) {
      await _note('tour ignoré : le tour précédent n\'est pas fini');
      return;
    }
    _busy = true;
    try {
      final vFolder = await getApplicationDocumentsDirectory();
      final vFiles = BackgroundFiles(vFolder);
      BleTp357Link.onBatterySeen = (pName, pLevel) =>
          unawaited(vFiles.noteBattery(pName, pLevel, DateTime.now()));
      BleTp357Link.onSignalSeen = (pName, pRssi) =>
          unawaited(vFiles.noteSignal(pName, pRssi, DateTime.now()));
      final vStart = DateTime.now();
      // Un écran lit l'historique ou lance un relevé de diagnostic : un seul accès à la fois
      if (await vFiles.bluetoothBusy(vStart)) {
        await FileDetailLog(vFolder).note('tour', 'ignoré : un écran se sert du Bluetooth');
        return;
      }
      var vMinutes = await vFiles.readIntervalMinutes();
      if (vMinutes == autoReadInterval) {
        vMinutes = adaptiveReadMinutes(vStart, moving: await _isMoving(vFolder, vFiles));
      }
      if (!readRoundDue(vStart, _lastRound, vMinutes)) {
        await FileDetailLog(vFolder).note(
          'tour',
          'ignoré : pas encore l\'heure (rythme $vMinutes min, dernier tour '
              '${_lastRound == null ? 'jamais' : 'il y a ${vStart.difference(_lastRound!).inMinutes} min'})',
        );
        return;
      }
      final vGap = _lastRound == null ? null : vStart.difference(_lastRound!).inSeconds;
      _lastRound = vStart;
      await vFiles.markRoundRunning(vStart);
      final vDetail = FileDetailLog(vFolder);
      final vDevices = await vFiles.loadFollowed();
      final vRadio = await _link.radioStatus();
      await vDetail.note(
        'tour',
        'début, ${vDevices.length} capteur(s) suivi(s), Bluetooth : $vRadio',
      );
      final vHeard = await _listen(vDetail, vDevices.length);
      _connectionEvents = 0;
      final vRanks = ranksToTry(
        vDevices.length,
        pAllMissedBefore: _lastRoundAllMissed,
        pHeard: vHeard,
        pRound: _roundCount++,
      );
      if (vRanks.length < vDevices.length) {
        await vDetail.note(
          'tour',
          'aucun capteur entendu après un tour sans mesure : un seul essayé (capteur '
              '${vRanks.first + 1}), sans doute loin de la maison',
        );
      }
      final vMissed = <int>[];
      for (final vRank in vRanks) {
        // Un capteur muet depuis plusieurs tours n'a droit qu'à un essai court
        final vEffort = readEffort(_misses[vDevices[vRank].id] ?? 0);
        if (!await _tryRead(
          vFiles,
          vDevices[vRank],
          vRank + 1,
          vDetail,
          pTries: vEffort.tries,
          pWait: vEffort.wait,
        )) {
          vMissed.add(vRank);
        }
      }
      // Reprise rapide des capteurs manqués, sans attendre le tour suivant, tant que le tour n'a
      // pas déjà trop duré
      final vRetry = [
        for (final vRank in vMissed)
          if (readEffort(_misses[vDevices[vRank].id] ?? 0).quickRetry) vRank,
      ];
      if (vRetry.isNotEmpty &&
          vRanks.length == vDevices.length &&
          DateTime.now().difference(vStart) < _quickRetryBudget) {
        await vDetail.note('tour', 'reprise rapide de ${vRetry.length} capteur(s)');
        await Future<void>.delayed(_quickRetryPause);
        for (final vRank in vRetry) {
          if (await _tryRead(
            vFiles,
            vDevices[vRank],
            vRank + 1,
            vDetail,
            pTries: 1,
            pWait: _quickRetryWait,
          )) {
            vMissed.remove(vRank);
          }
        }
      }
      // Le seul capteur essayé loin de la maison n'a pas répondu : les autres comptent manqués
      // aussi, sinon l'interruption du relevé ne serait plus signalée
      final vTriedMissed = vMissed.length;
      if (vRanks.length < vDevices.length && vTriedMissed == vRanks.length) {
        vMissed.addAll([
          for (var vRank = 0; vRank < vDevices.length; vRank++)
            if (!vRanks.contains(vRank)) vRank,
        ]);
      }
      for (final vRank in vMissed) {
        await _giveUp(vFiles, vDevices[vRank]);
      }
      _lastRoundAllMissed = vDevices.isNotEmpty && vMissed.length == vDevices.length;
      await _watchLink(vDetail, vRanks.length, vTriedMissed);
      await _logMisses(vFolder, vFiles, vDevices, vMissed, DateTime.now());
      await _traceRound(
        vFolder,
        RoundTrace(
          at: vStart,
          gapSeconds: vGap,
          seconds: DateTime.now().difference(vStart).inSeconds,
          dueMinutes: vMinutes,
          radio: vRadio,
          appOpen: await vFiles.isAppOpen(vStart, appOpenWindow),
          exempt: await _batteryExempt(),
          expected: vDevices.length,
          heard: vHeard,
          read: vDevices.length - vMissed.length,
          events: _connectionEvents,
        ),
      );
      await _plan(vFolder, vDetail);
      await _quota(vFolder, vDetail);
      await _summary(vFolder, vDetail);
      await _archive(vFolder, vDetail);
      await _exchange(vFolder, vDetail);
      await _nightly(vFolder, vDetail);
      await _reports(vFolder, vDetail);
      await _history(vFiles, vDevices, vDetail);
      await _catchUpHistory(vFolder, vFiles, vDevices, vDetail);
      await _gateway(vFolder, vFiles, vDevices, vDetail);
      await _widget(vFolder, vDetail);
      await vDetail.note('tour', 'fin après ${DateTime.now().difference(vStart).inSeconds} s');
    } finally {
      _busy = false;
      try {
        await BackgroundFiles(await getApplicationDocumentsDirectory()).clearRoundRunning();
      } on Object {
        // La marque périme seule au bout de quelques minutes
      }
    }
  }
}
