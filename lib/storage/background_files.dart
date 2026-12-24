import 'dart:convert';
import 'dart:io';
import 'dart:math';

import '../logic/airing.dart';
import '../logic/home_mode.dart';
import '../logic/alert_history.dart';
import '../logic/alerts.dart';
import '../logic/day_summary.dart';
import '../logic/archive_check.dart';
import '../logic/bluetooth_lock.dart';
import '../logic/battery_history.dart';
import '../logic/battery_notes.dart';
import '../logic/signal_notes.dart';
import '../logic/tp357.dart' show Tp357Battery;
import '../logic/exchange_folder.dart';
import '../logic/heating_costs.dart';
import '../logic/history_schedule.dart';
import '../logic/home_widget.dart';
import '../logic/pellet_runs.dart';
import '../logic/pending_readings.dart';
import '../logic/read_health.dart';
import '../logic/reports.dart';
import '../logic/response_times.dart';
import '../logic/reminders.dart';
import '../logic/fire_and_log.dart';
import 'settings_group.dart';

/// Fichiers partagés entre l'appli et le service d'arrière-plan, qui tourne dans un autre
/// processus Dart : ils ne partagent pas la mémoire, seulement ces deux fichiers.
///
/// Le service ajoute des lignes à `releves_en_attente.jsonl` ; l'appli les reprend et les range
/// dans ses capteurs. `suivi.json` liste les capteurs que le service doit relever.
class BackgroundFiles {
  BackgroundFiles(Directory pFolder)
    : folder = pFolder,
      _settings = SettingsGroup(pFolder, legacy: legacyBackgroundSettings),
      _pending = File('${pFolder.path}/releves_en_attente.jsonl'),
      _followed = File('${pFolder.path}/suivi.json'),
      _appOpen = File('${pFolder.path}/appli_ouverte.txt'),
      _summarySent = File('${pFolder.path}/resume_envoye.txt'),
      _health = File('${pFolder.path}/sante-releves.json'),
      _widgetRooms = File('${pFolder.path}/widget_pieces.json'),
      _reminders = File('${pFolder.path}/rappels.json'),
      _airingSettings = File('${pFolder.path}/aeration_reglages.json'),
      _levels = File('${pFolder.path}/niveaux_alertes.json'),
      _airing = File('${pFolder.path}/aeration_jusqua.txt'),
      _bluetoothBusy = File('${pFolder.path}/bluetooth-occupe.txt'),
      _roundRunning = File('${pFolder.path}/tour-en-cours.txt'),
      _batteries = File('${pFolder.path}/piles.json'),
      _batterySteps = File('${pFolder.path}/piles-historique.json'),
      _signals = File('${pFolder.path}/signal.json'),
      _archiveKey = File('${pFolder.path}/cle-archive.pub'),
      _archiveKeyChecked = File('${pFolder.path}/cle-archive-verifiee.txt'),
      _historyDone = File('${pFolder.path}/historique_planifie_fait.txt'),
      _catchUp = File('${pFolder.path}/historique_rattrapage.json'),
      _historyTries = File('${pFolder.path}/historique_planifie_essais.txt'),
      _historySensors = File('${pFolder.path}/historique_planifie_capteurs.txt'),
      _historyPending = File('${pFolder.path}/historique_en_attente.jsonl'),
      _eveningSent = File('${pFolder.path}/bilan_soir_envoye.txt'),
      _weeklySent = File('${pFolder.path}/bilan_semaine_envoye.txt'),
      _deviceTag = File('${pFolder.path}/echange-appareil.txt'),
      _exchangeState = File('${pFolder.path}/echange-etat.json'),
      _alertsSeen = File('${pFolder.path}/echange-alertes-vues.txt'),
      _responses = File('${pFolder.path}/$responseLogName'),
      _archiveReport = File('${pFolder.path}/archive_verification.json'),
      _alerts = File('${pFolder.path}/historique-alertes.jsonl');

  /// Dossier privé de l'appli, où se trouvent aussi les fichiers mis de côté parce qu'illisibles.
  final Directory folder;

  /// Réglages du relevé en arrière-plan, réunis dans un seul fichier (anciens fichiers repris).
  final SettingsGroup _settings;
  final File _pending;

  /// File d'attente des ajouts et rangements des relevés en attente, pour qu'un ajout ne tombe
  /// jamais dans le fichier en cours de rangement puis supprimé.
  Future<void> _pendingQueue = Future<void>.value();
  final File _responses;
  final File _followed;
  final File _appOpen;
  GroupedEntry get _summaryOn => _settings.entry('resume_actif.txt');
  final File _summarySent;
  final File _health;
  final File _widgetRooms;
  GroupedEntry get _summaryHour => _settings.entry('resume_heure.txt');
  GroupedEntry get _quiet => _settings.entry('heures-silencieuses.txt');
  GroupedEntry get _mode => _settings.entry('mode-appareil.txt');
  GroupedEntry get _exchangeFolder => _settings.entry('echange-dossier.txt');
  final File _deviceTag;
  final File _exchangeState;
  final File _alertsSeen;
  GroupedEntry get _exchangeRead => _settings.entry('echange-lecture.txt');
  GroupedEntry get _firstRun => _settings.entry('premier_lancement.txt');
  GroupedEntry get _archiveOn => _settings.entry('archive_actif.txt');
  final File _bluetoothBusy;
  final File _roundRunning;
  final File _batteries;
  final File _batterySteps;
  final File _signals;
  final File _archiveKey;
  final File _archiveKeyChecked;
  final File _archiveReport;
  GroupedEntry get _historyOn => _settings.entry('historique_planifie_actif.txt');
  GroupedEntry get _historyHour => _settings.entry('historique_planifie_heure.txt');
  final File _historyDone;
  final File _catchUp;
  final File _historyTries;
  final File _historySensors;
  final File _historyPending;
  GroupedEntry get _eveningOn => _settings.entry('bilan_soir_actif.txt');
  GroupedEntry get _eveningHour => _settings.entry('bilan_soir_heure.txt');
  final File _eveningSent;
  GroupedEntry get _weeklyOn => _settings.entry('bilan_semaine_actif.txt');
  final File _weeklySent;
  final File _airing;
  final File _levels;
  final File _airingSettings;
  final File _reminders;
  GroupedEntry get _interval => _settings.entry('releve_intervalle.txt');
  final File _alerts;

  Future<List<FollowedDevice>> loadFollowed() async =>
      await _followed.exists() ? parseFollowed(await _followed.readAsString()) : [];

  Future<void> saveFollowed(List<FollowedDevice> pDevices) =>
      _followed.writeAsString(followedJson(pDevices), flush: true);

  /// Ajoute une ligne à la fin du fichier des relevés en attente.
  Future<void> appendPending(String pLine) =>
      _inPendingQueue(() => _pending.writeAsString('$pLine\n', mode: FileMode.append, flush: true));

  /// Lance [pWork] après les ajouts et rangements déjà demandés, même si l'un d'eux a échoué.
  Future<T> _inPendingQueue<T>(Future<T> Function() pWork) {
    final rResult = _pendingQueue.then((_) => pWork());
    _pendingQueue = rResult.then<void>((_) {}, onError: (Object _) {});

    return rResult;
  }

  /// Relevés en attente, laissés dans le fichier : le service s'en sert pour décider sans les
  /// ranger à la place de l'appli.
  Future<List<PendingReading>> peekPending() async =>
      await _pending.exists() ? parsePending(await _pending.readAsString()) : [];

  /// L'appli ouverte note l'heure : tant que c'est récent, c'est elle qui applique le plan, et le
  /// service s'en abstient pour ne pas envoyer deux fois les mêmes commandes.
  Future<void> markAppOpen(DateTime pNow) =>
      _appOpen.writeAsString(pNow.toIso8601String(), flush: true);

  /// Vrai quand l'appli s'est signalée il y a moins de [pWithin].
  Future<bool> isAppOpen(DateTime pNow, Duration pWithin) async {
    if (!await _appOpen.exists()) {
      return false;
    }
    final vSeen = DateTime.tryParse(await _appOpen.readAsString());

    return vSeen != null && pNow.difference(vSeen) < pWithin;
  }

  /// Rôle de l'appareil, choisi dans « À propos » ; normal tant que rien n'est écrit.
  Future<HomeMode> homeMode() async =>
      HomeMode.parse(await _mode.exists() ? await _mode.readAsString() : null);

  Future<void> setHomeMode(HomeMode pMode) => _mode.writeAsString(pMode.name, flush: true);

  /// Dossier d'échange choisi (un dossier que l'outil de synchronisation partage), null si aucun.
  Future<String?> exchangeFolder() async {
    final vPath = await _exchangeFolder.exists()
        ? (await _exchangeFolder.readAsString()).trim()
        : '';

    return vPath.isEmpty ? null : vPath;
  }

  Future<void> setExchangeFolder(String? pPath) async {
    if (pPath == null || pPath.trim().isEmpty) {
      if (await _exchangeFolder.exists()) {
        await _exchangeFolder.delete();
      }
    } else {
      await _exchangeFolder.writeAsString(pPath.trim(), flush: true);
    }
  }

  /// Identifiant de cet appareil dans le dossier d'échange, tiré une seule fois.
  Future<String> deviceTag([Random? pRandom]) async {
    final vOld = await _deviceTag.exists() ? (await _deviceTag.readAsString()).trim() : '';
    if (exchangeTagOf(exchangeFileFor(vOld)) != null) {
      return vOld;
    }
    final rTag = newDeviceTag(pRandom ?? Random.secure());
    await _deviceTag.writeAsString(rTag, flush: true);

    return rTag;
  }

  /// Lire les fichiers des autres appareils : voulu par l'utilisateur, éteint au départ.
  Future<bool> exchangeReadEnabled() => _exchangeRead.exists();

  Future<void> setExchangeReadEnabled({required bool pOn}) async {
    if (pOn) {
      await _exchangeRead.writeAsString('1', flush: true);
    } else if (await _exchangeRead.exists()) {
      await _exchangeRead.delete();
    }
  }

  /// Date de la dernière alerte du relais déjà montrée.
  Future<DateTime?> exchangeAlertsSeen() async => await _alertsSeen.exists()
      ? DateTime.tryParse((await _alertsSeen.readAsString()).trim())
      : null;

  Future<void> setExchangeAlertsSeen(DateTime pAt) =>
      _alertsSeen.writeAsString(pAt.toIso8601String(), flush: true);

  Future<ExchangeState> exchangeState() async {
    if (!await _exchangeState.exists()) {
      return const ExchangeState();
    }
    try {
      final vJson = jsonDecode(await _exchangeState.readAsString()) as Map<String, dynamic>;
      DateTime? at(String pKey) => DateTime.tryParse('${vJson[pKey] ?? ''}');

      return ExchangeState(
        lastPublish: at('publish'),
        lastRead: at('read'),
        lastError: vJson['error'] as String?,
        lastRelayReading: at('relay'),
      );
    } on Object catch (pError, pStack) {
      noteQuietFailure('état de l\'échange', pError, pStack);
      return const ExchangeState();
    }
  }

  Future<void> saveExchangeState(ExchangeState pState) => _exchangeState.writeAsString(
    jsonEncode({
      'publish': pState.lastPublish?.toIso8601String(),
      'read': pState.lastRead?.toIso8601String(),
      'error': pState.lastError,
      'relay': pState.lastRelayReading?.toIso8601String(),
    }),
    flush: true,
  );

  /// Le résumé du matin est-il voulu ? L'appli écrit le fichier, le service le lit.
  Future<bool> summaryEnabled() => _summaryOn.exists();

  Future<void> setSummaryEnabled({required bool pOn}) async {
    if (pOn) {
      await _summaryOn.writeAsString('1', flush: true);
    } else if (await _summaryOn.exists()) {
      await _summaryOn.delete();
    }
  }

  /// Heure à partir de laquelle le résumé part : celle choisie, sinon [summaryHour].
  Future<int> summaryStartHour() async {
    if (!await _summaryHour.exists()) {
      return summaryHour;
    }
    final vHour = int.tryParse((await _summaryHour.readAsString()).trim());

    return vHour != null && vHour >= 0 && vHour <= 23 ? vHour : summaryHour;
  }

  Future<void> setSummaryStartHour(int pHour) =>
      _summaryHour.writeAsString('${pHour.clamp(0, 23)}', flush: true);

  /// Minutes entre deux relevés en arrière-plan : celles choisies, sinon [defaultReadInterval].
  Future<int> readIntervalMinutes() async {
    if (!await _interval.exists()) {
      return defaultReadInterval;
    }
    final vMinutes = int.tryParse((await _interval.readAsString()).trim());

    return vMinutes != null && readIntervalChoices.contains(vMinutes)
        ? vMinutes
        : defaultReadInterval;
  }

  Future<void> setReadIntervalMinutes(int pMinutes) =>
      _interval.writeAsString('$pMinutes', flush: true);

  /// Le premier lancement (présentation et rappels) a-t-il été fait ou passé ?
  Future<bool> firstRunDone() => _firstRun.exists();

  Future<void> markFirstRunDone() => _firstRun.writeAsString('1', flush: true);

  /// L'écran signale qu'il se sert du Bluetooth (historique, diagnostic) : le service saute son tour.
  Future<void> markBluetoothBusy(DateTime pAt) =>
      _bluetoothBusy.writeAsString(pAt.toIso8601String(), flush: true);

  /// Retire la marque. Le service et l'écran peuvent la retirer en même temps : un fichier déjà
  /// parti n'est pas une erreur (vu dans le journal du 13 décembre, en fin de relevé d'historique).
  Future<void> clearBluetoothBusy() async {
    try {
      await _bluetoothBusy.delete();
    } on PathNotFoundException {
      // Déjà retirée par l'autre côté
    }
  }

  /// Vrai quand un écran a signalé il y a peu qu'il se sert du Bluetooth.
  Future<bool> bluetoothBusy(DateTime pNow) async {
    try {
      if (!await _bluetoothBusy.exists()) {
        return false;
      }

      return bluetoothLockHeld(
        DateTime.tryParse((await _bluetoothBusy.readAsString()).trim()),
        pNow,
      );
    } on FileSystemException {
      // La marque a été retirée entre le test d'existence et la lecture : plus occupé.
      return false;
    }
  }

  /// Le service commence un tour de relevé : l'actualisation de l'écran attend qu'il finisse.
  Future<void> markRoundRunning(DateTime pAt) =>
      _roundRunning.writeAsString(pAt.toIso8601String(), flush: true);

  Future<void> clearRoundRunning() async {
    try {
      await _roundRunning.delete();
    } on PathNotFoundException {
      // Pas de marque : rien à retirer
    }
  }

  /// Vrai quand un tour de relevé en arrière-plan a commencé il y a peu et n'est pas fini.
  Future<bool> roundRunning(DateTime pNow) async {
    try {
      if (!await _roundRunning.exists()) {
        return false;
      }

      return roundLockHeld(DateTime.tryParse((await _roundRunning.readAsString()).trim()), pNow);
    } on FileSystemException {
      return false;
    }
  }

  /// Derniers paliers de pile vus dans les annonces des capteurs.
  Future<Map<String, BatteryNote>> loadBatteries() async =>
      await _batteries.exists() ? parseBatteryNotes(await _batteries.readAsString()) : {};

  /// Note le palier de pile d'un capteur ; le fichier ne change que si le palier change ou a plus
  /// d'une heure, pour ne pas réécrire à chaque annonce.
  Future<void> noteBattery(String pName, Tp357Battery pLevel, DateTime pAt) async {
    final vNotes = await loadBatteries();
    final vOld = vNotes[pName];
    if (vOld != null && vOld.level == pLevel && pAt.difference(vOld.at).inHours < 1) {
      return;
    }
    await _noteBatteryStep(pName, pLevel, pAt);
    vNotes[pName] = (level: pLevel, at: pAt);
    await _batteries.writeAsString(batteryNotesJson(vNotes), flush: true);
  }

  Future<Map<String, List<BatteryStep>>> loadBatteryHistory() async =>
      await _batterySteps.exists() ? parseBatteryHistory(await _batterySteps.readAsString()) : {};

  Future<void> _noteBatteryStep(String pName, Tp357Battery pLevel, DateTime pAt) async {
    final vHistory = await loadBatteryHistory();
    final vOld = vHistory[pName] ?? const <BatteryStep>[];
    final vNew = addBatteryStep(vOld, (level: pLevel, at: pAt));
    if (vNew.length == vOld.length) {
      return;
    }
    vHistory[pName] = vNew;
    await _batterySteps.writeAsString(batteryHistoryJson(vHistory), flush: true);
  }

  Future<Map<String, List<SignalSample>>> loadSignals() async =>
      await _signals.exists() ? parseSignalNotes(await _signals.readAsString()) : {};

  /// Note la force du signal d'un capteur ; un relevé trop proche du précédent n'écrit rien.
  Future<void> noteSignal(String pName, int pRssi, DateTime pAt) async {
    final vAll = await loadSignals();
    final vOld = vAll[pName] ?? const <SignalSample>[];
    final vNew = addSignalSample(vOld, (at: pAt, rssi: pRssi));
    if (identical(vNew, vOld)) {
      return;
    }
    vAll[pName] = vNew;
    await _signals.writeAsString(signalNotesJson(vAll), flush: true);
  }

  Future<bool> archiveEnabled() => _archiveOn.exists();

  /// Relecture de la dernière archive écrite ; null avant la première ou si le fichier est abîmé.
  Future<ArchiveReport?> archiveReport() async => await _archiveReport.exists()
      ? parseArchiveReport(await _archiveReport.readAsString())
      : null;

  Future<void> saveArchiveReport(ArchiveReport pReport) async {
    await _archiveReport.parent.create(recursive: true);
    await _archiveReport.writeAsString(archiveReportJson(pReport), flush: true);
  }

  /// Clé publique qui chiffre l'archive automatique ; null tant que le chiffrement n'est pas voulu.
  Future<String?> archiveKey() async {
    if (!await _archiveKey.exists()) {
      return null;
    }
    final vText = (await _archiveKey.readAsString()).trim();

    return vText.isEmpty ? null : vText;
  }

  Future<void> saveArchiveKey(String pPublicKey) =>
      _archiveKey.writeAsString(pPublicKey, flush: true);

  /// Dernier jour où la clé de récupération a ouvert une archive ; null si jamais.
  Future<DateTime?> archiveKeyChecked() async => await _archiveKeyChecked.exists()
      ? DateTime.tryParse((await _archiveKeyChecked.readAsString()).trim())
      : null;

  Future<void> markArchiveKeyChecked(DateTime pAt) =>
      _archiveKeyChecked.writeAsString(pAt.toIso8601String(), flush: true);

  Future<void> removeArchiveKey() async {
    if (await _archiveKey.exists()) {
      await _archiveKey.delete();
    }
  }

  Future<void> setArchiveEnabled({required bool pOn}) async {
    if (pOn) {
      await _archiveOn.writeAsString('1', flush: true);
    } else if (await _archiveOn.exists()) {
      await _archiveOn.delete();
    }
  }

  /// Journal de marche du poêle, pour les rappels d'entretien selon l'usage.
  Future<PelletRuns> loadPelletRuns() async {
    final vFile = File('${folder.path}/marche-poele.json');

    return await vFile.exists() ? parsePelletRuns(await vFile.readAsString()) : const PelletRuns();
  }

  Future<List<Reminder>> loadReminders() async =>
      await _reminders.exists() ? parseReminders(await _reminders.readAsString()) : [];

  Future<void> saveReminders(List<Reminder> pReminders) =>
      _reminders.writeAsString(remindersJson(pReminders), flush: true);

  Future<AiringSettings> airingSettings() async => await _airingSettings.exists()
      ? parseAiringSettings(await _airingSettings.readAsString())
      : const AiringSettings();

  Future<void> setAiringSettings(AiringSettings pSettings) =>
      _airingSettings.writeAsString(pSettings.toJson(), flush: true);

  Future<Map<AlertKind, AlertLevel>> alertLevels() async =>
      await _levels.exists() ? parseAlertLevels(await _levels.readAsString()) : {};

  Future<void> setAlertLevels(Map<AlertKind, AlertLevel> pLevels) =>
      _levels.writeAsString(alertLevelsJson(pLevels), flush: true);

  Future<bool> historyEnabled() => _historyOn.exists();

  Future<void> setHistoryEnabled({required bool pOn}) async {
    if (pOn) {
      await _historyOn.writeAsString('1', flush: true);
    } else if (await _historyOn.exists()) {
      await _historyOn.delete();
    }
  }

  /// Heure de la récupération planifiée : celle choisie parmi [historyHourChoices], sinon
  /// [historyDefaultHour].
  Future<int> historyStartHour() async {
    final vHour = await _historyHour.exists()
        ? int.tryParse((await _historyHour.readAsString()).trim())
        : null;

    return vHour != null && historyHourChoices.contains(vHour) ? vHour : historyDefaultHour;
  }

  Future<void> setHistoryStartHour(int pHour) => _historyHour.writeAsString('$pHour', flush: true);

  Future<DateTime?> lastHistoryDone() async =>
      await _historyDone.exists() ? DateTime.tryParse(await _historyDone.readAsString()) : null;

  Future<void> markHistoryDone(DateTime pNow) =>
      _historyDone.writeAsString(pNow.toIso8601String(), flush: true);

  /// Dernier rattrapage de l'historique après une absence, null s'il n'y en a pas eu.
  Future<CatchUpResult?> lastCatchUp() async =>
      parseCatchUp(await _catchUp.exists() ? await _catchUp.readAsString() : null);

  Future<void> saveCatchUp(CatchUpResult pResult) =>
      _catchUp.writeAsString(catchUpJson(pResult), flush: true);

  /// Essais déjà faits aujourd'hui, pour ne pas retenter sans fin un capteur qui ne répond pas.
  Future<int> historyTriesToday(DateTime pNow) async => historyTriesOf(
    await _historyTries.exists() ? await _historyTries.readAsString() : null,
    pNow,
  );

  Future<void> noteHistoryTry(DateTime pNow, int pTries) =>
      _historyTries.writeAsString(historyTriesLine(pNow, pTries), flush: true);

  /// Capteurs dont l'historique est déjà récupéré aujourd'hui : un nouvel essai ne les relit pas.
  Future<Set<String>> historyDoneSensors(DateTime pNow) async => historyDoneOf(
    await _historySensors.exists() ? await _historySensors.readAsString() : null,
    pNow,
  );

  Future<void> noteHistorySensorDone(DateTime pNow, String pName) async {
    final vKept = [
      for (final vName in await historyDoneSensors(pNow)) historyDoneLine(pNow, vName),
      historyDoneLine(pNow, pName),
    ];
    await _historySensors.writeAsString('${vKept.join('\n')}\n', flush: true);
  }

  /// Ajoute des lignes (même format que les relevés en attente) à la fin du fichier de
  /// l'historique récupéré en arrière-plan ; l'appli les range au prochain lancement.
  Future<void> appendHistory(List<String> pLines) async {
    if (pLines.isEmpty) {
      return;
    }
    await _historyPending.writeAsString(
      '${pLines.join('\n')}\n',
      mode: FileMode.append,
      flush: true,
    );
  }

  /// Historique récupéré, retiré du fichier : même méthode que [takePending].
  Future<List<PendingReading>> takeHistory() async {
    if (!await _historyPending.exists()) {
      return [];
    }
    final vTaking = File('${_historyPending.path}.lecture');
    await _historyPending.rename(vTaking.path);

    return parsePending(await _readSettled(vTaking));
  }

  Future<bool> eveningEnabled() => _eveningOn.exists();

  Future<void> setEveningEnabled({required bool pOn}) async {
    if (pOn) {
      await _eveningOn.writeAsString('1', flush: true);
    } else if (await _eveningOn.exists()) {
      await _eveningOn.delete();
    }
  }

  /// Heure du bilan du soir : celle choisie parmi [eveningHourChoices], sinon [eveningHour].
  Future<int> eveningStartHour() async {
    final vHour = await _eveningHour.exists()
        ? int.tryParse((await _eveningHour.readAsString()).trim())
        : null;

    return vHour != null && eveningHourChoices.contains(vHour) ? vHour : eveningHour;
  }

  Future<void> setEveningStartHour(int pHour) => _eveningHour.writeAsString('$pHour', flush: true);

  Future<DateTime?> lastEvening() async =>
      await _eveningSent.exists() ? DateTime.tryParse(await _eveningSent.readAsString()) : null;

  Future<void> markEveningSent(DateTime pNow) =>
      _eveningSent.writeAsString(pNow.toIso8601String(), flush: true);

  Future<bool> weeklyEnabled() => _weeklyOn.exists();

  Future<void> setWeeklyEnabled({required bool pOn}) async {
    if (pOn) {
      await _weeklyOn.writeAsString('1', flush: true);
    } else if (await _weeklyOn.exists()) {
      await _weeklyOn.delete();
    }
  }

  Future<DateTime?> lastWeekly() async =>
      await _weeklySent.exists() ? DateTime.tryParse(await _weeklySent.readAsString()) : null;

  Future<void> markWeeklySent(DateTime pNow) =>
      _weeklySent.writeAsString(pNow.toIso8601String(), flush: true);

  /// Fin de l'aération lancée par le scénario, null quand il n'y en a pas.
  Future<DateTime?> airingUntil() async =>
      await _airing.exists() ? DateTime.tryParse((await _airing.readAsString()).trim()) : null;

  Future<void> setAiringUntil(DateTime? pUntil) =>
      _airing.writeAsString(pUntil?.toIso8601String() ?? '', flush: true);

  /// Heures silencieuses (« 22-7 »), null quand il n'y en a pas : seul le gel sonne dans la plage.
  Future<OffPeak?> quietHours() async {
    if (!await _quiet.exists()) {
      return null;
    }
    final vParts = (await _quiet.readAsString()).trim().split('-');
    final vStart = vParts.length == 2 ? int.tryParse(vParts[0]) : null;
    final vEnd = vParts.length == 2 ? int.tryParse(vParts[1]) : null;
    if (vStart == null || vEnd == null) {
      return null;
    }
    final vQuiet = OffPeak(startHour: vStart, endHour: vEnd);

    return vQuiet.isValid ? vQuiet : null;
  }

  Future<void> setQuietHours(OffPeak? pQuiet) => pQuiet == null || !pQuiet.isValid
      ? _quiet.writeAsString('', flush: true)
      : _quiet.writeAsString('${pQuiet.startHour}-${pQuiet.endHour}', flush: true);

  Future<List<AlertEntry>> loadAlertHistory() async =>
      await _alerts.exists() ? parseAlertHistory(await _alerts.readAsString()) : [];

  Future<void> saveAlertHistory(List<AlertEntry> pEntries) =>
      _alerts.writeAsString(alertHistoryText(pEntries), flush: true);

  /// Date du dernier résumé envoyé, null s'il n'en est jamais parti.
  Future<DateTime?> lastSummary() async =>
      await _summarySent.exists() ? DateTime.tryParse(await _summarySent.readAsString()) : null;

  Future<void> markSummarySent(DateTime pNow) =>
      _summarySent.writeAsString(pNow.toIso8601String(), flush: true);

  /// Pièces choisies pour le widget d'écran d'accueil ; vide quand Home choisit seul.
  Future<List<String>> widgetRooms() async =>
      await _widgetRooms.exists() ? parseWidgetRooms(await _widgetRooms.readAsString()) : [];

  Future<void> setWidgetRooms(List<String> pRooms) =>
      _widgetRooms.writeAsString(widgetRoomsJson(pRooms), flush: true);

  /// Santé du relevé en arrière-plan : le service l'écrit à chaque tour, l'appli la lit.
  Future<ReadHealth> loadHealth() async =>
      await _health.exists() ? parseReadHealth(await _health.readAsString()) : const ReadHealth();

  /// Temps de réponse des clims, du poêle et des relais, notés par l'appli et par le service.
  Future<List<ResponseSample>> loadResponses() async =>
      await _responses.exists() ? parseResponses(await _responses.readAsString()) : const [];

  Future<void> saveHealth(ReadHealth pHealth) =>
      _health.writeAsString(readHealthJson(pHealth), flush: true);

  /// Relevés en attente, retirés du fichier. Le fichier est d'abord renommé : une ligne ajoutée
  /// par le service pendant la lecture va dans un nouveau fichier, sans rien perdre.
  Future<List<PendingReading>> takePending() => _inPendingQueue(() async {
    if (!await _pending.exists()) {
      return <PendingReading>[];
    }
    final vTaking = File('${_pending.path}.lecture');
    await _pending.rename(vTaking.path);

    return parsePending(await _readSettled(vTaking));
  });

  /// Lit puis supprime un fichier venant d'être renommé. Un ajout ouvert juste avant le
  /// renommage écrit encore dans ce fichier : on le relit jusqu'à ce que sa taille ne bouge plus
  /// sur deux lectures de suite, pour ne rien perdre. Pas de minuterie : les tests d'écran
  /// tournent sur une horloge simulée.
  Future<String> _readSettled(File pFile) async {
    var vText = await pFile.readAsString();
    var vStable = 0;
    for (var vRound = 0; vRound < 8 && vStable < 2; vRound++) {
      final vAgain = await pFile.readAsString();
      vStable = vAgain.length == vText.length ? vStable + 1 : 0;
      vText = vAgain;
    }
    await pFile.delete();

    return vText;
  }
}
