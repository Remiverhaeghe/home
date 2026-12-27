import 'package:flutter/foundation.dart';

import '../ble/tp357_link.dart';
import '../ble/xiaomi_link.dart';
import '../logic/bluetooth_lock.dart';
import '../logic/climate_exchange.dart';
import '../logic/clim_fallback.dart';
import '../logic/first_within.dart';
import '../logic/house.dart';
import '../logic/old_readings.dart';
import '../logic/pending_readings.dart';
import '../logic/periods.dart';
import '../logic/probes.dart';
import '../logic/reading.dart';
import '../logic/reading_check.dart';
import '../logic/sensor_log.dart';
import '../logic/sensor_merge.dart';
import '../logic/xiaomi_atc.dart';
import '../storage/detail_log.dart';
import '../storage/label_store.dart';
import '../storage/probe_store.dart';
import '../storage/sensor_store.dart';
import '../logic/fire_and_log.dart';

/// Capteurs affichés par l'appli, et import d'un fichier d'échange.
class SensorsController extends ChangeNotifier {
  SensorsController(this._store, [LabelStore? pLabels])
    : _labelStore = pLabels ?? MemoryLabelStore();

  final SensorStore _store;
  final LabelStore _labelStore;
  Map<String, String> _labels = {};
  List<Sensor> _sensors = [];
  ExchangeProblem? _problem;

  /// Les capteurs avec le nom que l'utilisateur leur a donné.
  List<Sensor> get sensors =>
      List.unmodifiable([for (final vSensor in _sensors) vSensor.withLabel(_labels[vSensor.name])]);

  ProbeStore? _probeStore;
  Map<String, String> Function() _probeNames = () => const {};
  ProbeLog _probes = const ProbeLog();

  /// Sondes des clims, telles qu'elles étaient à la dernière lecture.
  ProbeLog get probes => _probes;

  DateTime? _probesLoadedAt;
  var _probesLoading = false;

  /// Branche le journal des sondes des clims : quand les capteurs d'une pièce ne répondent plus,
  /// [live] prend la température de ses clims. [pNames] donne le nom affiché de chaque sonde.
  Future<void> attachProbes(ProbeStore pStore, Map<String, String> Function() pNames) async {
    _probeStore = pStore;
    _probeNames = pNames;
    await reloadProbes();
  }

  /// Relit le journal des sondes (écrit aussi par le service d'arrière-plan).
  Future<void> reloadProbes() async {
    final vStore = _probeStore;
    if (vStore == null) {
      return;
    }
    _probesLoading = true;
    try {
      _probes = await vStore.load();
      _probesLoadedAt = DateTime.now();
    } finally {
      _probesLoading = false;
    }
    notifyListeners();
  }

  /// Le journal est écrit à part (service d'arrière-plan, relève des clims) : on le relit quand
  /// la copie en mémoire a plus de cinq minutes.
  void _refreshProbesIfOld() {
    final vLoaded = _probesLoadedAt;
    if (_probeStore == null || _probesLoading) {
      return;
    }
    if (vLoaded == null || DateTime.now().difference(vLoaded) > const Duration(minutes: 5)) {
      fireAndLog('sondes des clims (pièces)', reloadProbes());
    }
  }

  /// Les capteurs à montrer à l'instant [pNow] : ceux d'une pièce dont tous les relevés sont
  /// périmés sont remplacés par la sonde de ses clims, quand elle est fraîche.
  ClimFallback live(House pHouse, DateTime pNow) {
    _refreshProbesIfOld();

    return withClimFallback(
      pSensors: sensors,
      pProbes: _probes,
      pProbeNames: _probeNames(),
      pHouse: pHouse,
      pNow: pNow,
    );
  }

  /// Donne un nom à un capteur, par exemple l'endroit où il se trouve. Un nom vide le retire.
  Future<void> rename(String pSensorName, String pLabel) async {
    final vLabel = pLabel.trim();
    _labels = {..._labels};
    if (vLabel.isEmpty || vLabel == pSensorName) {
      _labels.remove(pSensorName);
    } else {
      _labels[pSensorName] = vLabel;
    }
    await _labelStore.save(_labels);
    notifyListeners();
  }

  /// Dernier problème d'import, null si le dernier import s'est bien passé.
  ExchangeProblem? get problem => _problem;

  Future<void> load() async {
    _sensors = await _store.load();
    _labels = await _labelStore.load();
    notifyListeners();
  }

  /// Ajoute les capteurs d'un fichier d'échange. Renvoie le nombre de capteurs lus, ou null si le
  /// fichier est refusé (le motif est alors dans [problem]).
  Future<int?> importText(String pJson) async {
    final int? rCount;
    try {
      final vIncoming = parseExchange(pJson);
      _sensors = mergeSensors(_sensors, vIncoming);
      await _store.save(_sensors);
      _problem = null;
      rCount = vIncoming.length;
    } on ExchangeException catch (vError) {
      _problem = vError.problem;
      notifyListeners();

      return null;
    }
    notifyListeners();

    return rCount;
  }

  /// Range des relevés (un export ThermoPro) dans le capteur [pSensorName], créé s'il n'existe pas ;
  /// un relevé à la même date est remplacé. Renvoie le nombre de relevés rangés.
  Future<int> importReadings(String pSensorName, List<Reading> pReadings) async {
    _sensors = mergeSensors(_sensors, [Sensor(name: pSensorName, readings: pReadings)]);
    await _store.save(_sensors);
    notifyListeners();

    return pReadings.length;
  }

  /// Garde une mesure lue en direct sur un capteur, sauf si elle suit de trop près la précédente.
  Future<void> addLiveReading(String pName, Reading pReading) async {
    final vBefore = _sensors;
    _sensors = withLiveReading(_sensors, pName, pReading);
    if (identical(_sensors, vBefore)) {
      return;
    }
    await _store.save(_sensors);
    notifyListeners();
  }

  /// Déplace les relevés de la période [pFrom] à [pTo] du capteur [pSensorName] vers le capteur
  /// [pNewName], créé s'il n'existe pas : un capteur qui a changé de pièce devient un capteur par
  /// pièce. Refuse (false) un nom vide ou identique, un capteur inconnu, une période sans relevé
  /// ou qui est tout le capteur.
  Future<bool> splitPeriod(
    String pSensorName,
    DateTime pFrom,
    DateTime pTo,
    String pNewName,
  ) async {
    final vName = pNewName.trim();
    final vSource = _sensors.where((pSensor) => pSensor.name == pSensorName).firstOrNull;
    if (vSource == null || vName.isEmpty || vName.toLowerCase() == pSensorName.toLowerCase()) {
      return false;
    }
    final vSplit = separatePeriod(vSource.readings, pFrom, pTo);
    if (vSplit.moved.isEmpty || vSplit.kept.isEmpty) {
      return false;
    }
    final vRest = Sensor(name: vSource.name, readings: vSplit.kept);
    _sensors = mergeSensors(
      [for (final vSensor in _sensors) vSensor.name == vSource.name ? vRest : vSensor],
      [Sensor(name: vName, readings: vSplit.moved)],
    );
    await _store.save(_sensors);
    notifyListeners();

    return true;
  }

  /// Retire de tous les capteurs les relevés impossibles, datés du futur ou en double. Renvoie le
  /// nombre de relevés retirés ; rien n'est écrit quand tout est en ordre.
  Future<int> repairReadings(DateTime pNow) async {
    var vRemoved = 0;
    final vRepaired = <Sensor>[];
    for (final vSensor in _sensors) {
      final vKept = repairedReadings(vSensor.readings, pNow);
      vRemoved += vSensor.readings.length - vKept.length;
      vRepaired.add(
        vKept.length == vSensor.readings.length
            ? vSensor
            : Sensor(name: vSensor.name, readings: vKept, label: vSensor.label),
      );
    }
    if (vRemoved > 0) {
      _sensors = vRepaired;
      await _store.save(_sensors);
      notifyListeners();
    }

    return vRemoved;
  }

  /// Retire un capteur et le nom qu'on lui avait donné : il disparaît de la liste. À appeler une fois
  /// ses relevés enregistrés ailleurs. Renvoie false pour un capteur inconnu.
  Future<bool> removeSensor(String pSensorName) async {
    if (!_sensors.any((pSensor) => pSensor.name == pSensorName)) {
      return false;
    }
    _sensors = [
      for (final vSensor in _sensors)
        if (vSensor.name != pSensorName) vSensor,
    ];
    await _store.save(_sensors);
    if (_labels.containsKey(pSensorName)) {
      _labels = {..._labels}..remove(pSensorName);
      await _labelStore.save(_labels);
    }
    notifyListeners();

    return true;
  }

  /// Retire les relevés plus vieux que [oldReadingAfter] (après leur archivage). Renvoie le nombre
  /// de relevés retirés.
  Future<int> removeOldReadings(DateTime pNow) async {
    final vCount = oldReadingCount(_sensors, pNow);
    if (vCount == 0) {
      return 0;
    }
    _sensors = withoutOldReadings(_sensors, pNow);
    await _store.save(_sensors);
    notifyListeners();

    return vCount;
  }

  DateTime? _lastRefresh;

  /// Vrai quand chaque capteur suivi a une mesure plus récente que [pWithin] : rien à relire.
  bool hasFreshReadings(DateTime pNow, Duration pWithin) =>
      sensors.isNotEmpty &&
      sensors.every((pSensor) {
        final vLast = pSensor.last?.at;

        return vLast != null && pNow.difference(vLast) < pWithin;
      });

  /// Dernière actualisation par Bluetooth, null avant la première.
  DateTime? get lastRefresh => _lastRefresh;

  /// Actualise par Bluetooth si la dernière actualisation date de [pStale] ou plus, ou n'a pas eu
  /// lieu. Renvoie le nombre de capteurs lus, ou null quand rien n'était à faire. La date est
  /// prise avant la recherche : deux retours rapprochés ne lancent pas deux recherches.
  Future<int?> refreshIfStale(
    Tp357Link pLink,
    DateTime pNow, {
    Duration pStale = const Duration(minutes: 10),
    Duration pScan = const Duration(seconds: 6),
    DetailLog? pDetail,
    Future<bool> Function()? pRoundRunning,
    Duration pPoll = const Duration(seconds: 3),
    Duration pWaitMax = roundWaitMax,
    Future<void> Function()? pHold,
    Future<void> Function()? pRelease,
  }) async {
    final vLast = _lastRefresh;
    if (vLast != null && pNow.difference(vLast) < pStale) {
      return null;
    }
    var vNow = pNow;
    // Un tour en arrière-plan tient déjà les capteurs : on attend qu'il finisse, ses mesures
    // suffiront peut-être (vu le 15 décembre : trois échecs de 35 s pendant un tour)
    if (pRoundRunning != null && await pRoundRunning()) {
      await pDetail?.note('actualisation', 'relevé en arrière-plan en cours : attente de sa fin');
      var vWaited = Duration.zero;
      while (vWaited < pWaitMax && await pRoundRunning()) {
        await Future<void>.delayed(pPoll);
        vWaited += pPoll;
      }
      vNow = vNow.add(vWaited);
    }
    // Le relevé en arrière-plan vient de lire les capteurs : se connecter tout de suite après les
    // fait échouer (un capteur n'accepte qu'une connexion et met du temps à se libérer)
    if (hasFreshReadings(vNow, pStale)) {
      await pDetail?.note(
        'actualisation',
        'ouverture de l\'appli : mesures récentes, pas de connexion',
      );

      return null;
    }
    _lastRefresh = vNow;
    await pDetail?.note('actualisation', 'ouverture de l\'appli : actualisation automatique');
    // Le service saute son tour pendant que l'écran se connecte aux capteurs
    await pHold?.call();
    try {
      return await refreshFromBluetooth(
        pLink,
        pScan: pScan,
        pExpected: sensors.length,
        pDetail: pDetail,
      );
    } finally {
      await pRelease?.call();
    }
  }

  /// Cherche les capteurs à portée pendant [pScan], puis lit une mesure sur chacun (au plus [pWait]
  /// d'attente) et la range. Renvoie le nombre de capteurs lus.
  Future<int> refreshFromBluetooth(
    Tp357Link pLink, {
    Duration pScan = const Duration(seconds: 6),
    Duration pWait = const Duration(seconds: 35),
    DetailLog? pDetail,
    int? pExpected,
  }) async {
    final vWatch = Stopwatch()..start();
    // La recherche s'arrête dès que tous les capteurs attendus sont vus, ou au bout de [pScan] en
    // tout : une recherche qui ne démarre pas ne bloque plus la lecture pendant un quart d'heure
    final vDevices = await collectWithin(pLink.scan(), pScan, pMax: pExpected);
    await pDetail?.note(
      'actualisation',
      'recherche : ${vDevices.length} capteur(s) vu(s) en '
          '${(vWatch.elapsedMilliseconds / 1000).toStringAsFixed(1)} s'
          '${pExpected == null ? '' : ' (attendus : $pExpected)'}',
    );
    // Un capteur après l'autre : Android ne tient pas bien plusieurs connexions Bluetooth à la fois,
    // lues ensemble un seul répondait (en 19 s) et les autres expiraient
    final vResults = <bool>[];
    for (var vRank = 0; vRank < vDevices.length; vRank++) {
      vResults.add(await _readOnce(pLink, vDevices[vRank], pWait, vRank + 1, pDetail));
    }
    await pDetail?.note(
      'actualisation',
      '${vDevices.length} capteur(s) à portée, ${vResults.where((pRead) => pRead).length} mesure(s) '
          'lue(s), tour en ${(vWatch.elapsedMilliseconds / 1000).toStringAsFixed(1)} s',
    );

    return vResults.where((pRead) => pRead).length;
  }

  Future<bool> _readOnce(
    Tp357Link pLink,
    Tp357Device pDevice,
    Duration pWait,
    int pRank,
    DetailLog? pDetail,
  ) async {
    final vWatch = Stopwatch()..start();
    try {
      final vValue = await firstWithin(pLink.live(pDevice.id), pWait);
      await addLiveReading(
        pDevice.name,
        Reading(at: DateTime.now(), temp: vValue.temp, humidity: vValue.humidity),
      );
      await pDetail?.note(
        'actualisation',
        'capteur $pRank ${pDevice.name} : mesure en ${(vWatch.elapsedMilliseconds / 1000).toStringAsFixed(1)} s',
      );

      return true;
    } on Object catch (pCaught) {
      // Capteur sorti de portée ou occupé par l'appli du fabricant : on passe au suivant
      await pDetail?.note(
        'actualisation',
        'capteur $pRank ${pDevice.name} : échec après ${(vWatch.elapsedMilliseconds / 1000).toStringAsFixed(1)} s '
            '(${pCaught.runtimeType})',
      );

      return false;
    }
  }

  /// Écoute les annonces des capteurs Xiaomi pendant [pListen] et range la dernière mesure de
  /// chacun. Renvoie le nombre de capteurs entendus.
  Future<int> refreshFromXiaomi(
    XiaomiLink pLink, {
    Duration pListen = const Duration(seconds: 6),
    DateTime Function() pClock = DateTime.now,
  }) async {
    final vLatest = <String, AtcReading>{};
    try {
      await for (final vReading in pLink.listen(pListen)) {
        vLatest[vReading.mac] = vReading;
      }
    } on Object catch (pError, pStack) {
      noteQuietFailure('capteurs : lecture Bluetooth', pError, pStack);
      // Bluetooth coupé ou refusé : les autres capteurs restent lus
    }
    for (final vReading in vLatest.values) {
      await addLiveReading(
        xiaomiSensorName(vReading.mac),
        Reading(at: pClock(), temp: vReading.temp, humidity: vReading.humidity),
      );
    }

    return vLatest.length;
  }

  /// Range l'historique récupéré en arrière-plan. [pTake] le rend et le retire de son fichier. Les
  /// relevés sont fusionnés à leur place dans le temps, sans doublon.
  Future<void> syncHistory(Future<List<PendingReading>> Function() pTake) async {
    final vTaken = await pTake();
    if (vTaken.isEmpty) {
      return;
    }
    final vBySensor = <String, List<Reading>>{};
    for (final vItem in vTaken) {
      (vBySensor[vItem.sensor] ??= []).add(vItem.reading);
    }
    _sensors = mergeSensors(_sensors, [
      for (final vEntry in vBySensor.entries) Sensor(name: vEntry.key, readings: vEntry.value),
    ]);
    await _store.save(_sensors);
    notifyListeners();
  }

  /// Range les relevés pris en arrière-plan. [pTake] les rend et les retire de leur fichier.
  Future<void> syncPending(Future<List<PendingReading>> Function() pTake) async {
    final vPending = await pTake();
    if (vPending.isEmpty) {
      return;
    }
    final vBefore = _sensors;
    _sensors = applyPending(_sensors, vPending);
    if (identical(_sensors, vBefore)) {
      return;
    }
    await _store.save(_sensors);
    notifyListeners();
  }
}
