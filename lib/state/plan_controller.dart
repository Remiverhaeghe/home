import 'package:flutter/foundation.dart';

import '../logic/command_history.dart';
import '../logic/alerts.dart';
import '../logic/automations.dart';
import '../logic/boost.dart';
import '../logic/scenarios.dart';
import '../logic/house_calendar.dart';
import '../logic/comfort.dart';
import '../logic/daikin.dart';
import '../logic/host_mask.dart';
import '../logic/manual_hold.dart';
import '../logic/onecta_plan.dart';
import '../logic/plan.dart';
import '../logic/plan_pause.dart';
import '../logic/ready_goal.dart';
import '../logic/reading.dart';
import '../logic/rule_check.dart';
import '../logic/vacation.dart';
import '../storage/goal_store.dart';
import '../storage/pause_store.dart';
import '../storage/plan_store.dart';
import '../storage/probe_store.dart';
import '../storage/settings_journal.dart';
import 'ac_controller.dart';
import 'onecta_controller.dart';
import 'sensors_controller.dart';

/// Pilotage de la maison : réglages des pièces, des règles et des vacances, et application du plan
/// à chaque passage de [tick].
class PlanController extends ChangeNotifier {
  PlanController(
    this._store,
    this._ac,
    this._sensors, {
    SettingsJournal? journal,
    GoalStore? goalStore,
    PauseStore? pauseStore,
  }) : _journal = journal,
       _goalStore = goalStore,
       _pauseStore = pauseStore;

  /// Capteurs suivis en arrière-plan, seuls à pouvoir être signalés muets ; null avant la première
  /// lecture de la liste, tous sont alors surveillés.
  Set<String>? watched;

  /// Capteurs placés dehors : l'humidité de l'air extérieur ne dit pas d'aérer la maison.
  Set<String> outdoor = const {};

  /// Seuils de gel et d'humidité propres à certains capteurs.
  Map<String, SensorLimits> limits = const {};

  /// Pièce de chaque capteur de l'intérieur, pour repérer un capteur qui dérive.
  Map<String, String> sensorRoomOf = const {};

  /// Le poêle à pellets est allumé : la clim ne chauffe pas en plus, sauf s'il fait très froid.
  bool stoveRunning = false;

  final PlanStore _store;
  final AcController _ac;
  final SensorsController _sensors;
  final GoalStore? _goalStore;
  var _goals = <ReadyGoal>[];
  final PauseStore? _pauseStore;
  DateTime? _pausedUntil;

  /// Journal des réglages changés ; null dans le service d'arrière-plan, qui ne règle rien.
  final SettingsJournal? _journal;
  var _settings = const PlanSettings();
  final _lastRuns = <String, DateTime>{};
  final _windowSince = <String, DateTime>{};
  var _knownAlerts = <String>{};
  final _silentSince = <String, DateTime>{};
  var _applied = <PlanCommand>[];

  List<Room> get rooms => _settings.rooms;
  List<AutoRule> get rules => _settings.rules;

  /// Dernière fois qu'une règle a envoyé une commande depuis l'ouverture de l'appli ; null sinon.
  DateTime? lastRunOf(AutoRule pRule) => _lastRuns[pRule.key];

  /// Essai à blanc d'une règle d'après les dernières mesures et l'état connu des clims.
  RuleCheck checkRule(AutoRule pRule, DateTime pNow) {
    final vControls = <String, DaikinControl>{};
    for (final vUnit in _ac.units) {
      final vState = _ac.statusOf(vUnit.host)?.state;
      if (vState != null) {
        vControls[vUnit.host] = vState.control;
      }
    }

    return runRuleCheck(
      pRule: pRule,
      pUnits: _ac.units,
      pSensors: _sensors.sensors,
      pControls: vControls,
      pNow: pNow,
      pLastRun: _lastRuns[pRule.key],
      pStoveOn: stoveRunning,
    );
  }

  /// Sous cette température, la clim peut chauffer en plus du poêle.
  double get stoveColdBelow => _settings.stoveColdBelow;

  /// Au-dessus de ce taux d'humidité, une alerte est donnée.
  double get humidityAlertAt => _settings.humidityAlertAt;

  /// Coups de chaud enregistrés, en cours ou passés.
  List<Boost> get boosts => _settings.boosts;
  VacationMode? get vacation => _settings.vacation;

  /// Jours de repos, fériés et télétravail.
  HouseCalendar get calendar => _settings.calendar;

  /// Commandes envoyées lors du dernier passage.
  List<PlanCommand> get applied => List.unmodifiable(_applied);

  Room? roomOf(String pHost) => rooms.where((pRoom) => pRoom.acHost == pHost).firstOrNull;

  /// Objectifs « pièce prête » : une température à une heure, une fois ou certains jours.
  List<ReadyGoal> get goals => List.unmodifiable(_goals);

  Future<void> load() async {
    _settings = await _store.load();
    _goals = await _goalStore?.load() ?? [];
    _pausedUntil = await _pauseStore?.load();
    notifyListeners();
  }

  /// Fin de la pause choisie, null sans pause ; passée, elle ne compte plus (voir [isPaused]).
  DateTime? get pausedUntil => _pausedUntil;

  /// Le plan laisse la main : il ne commande aucune clim à l'instant [pNow].
  bool isPaused(DateTime pNow) => isPauseActive(_pausedUntil, pNow);

  /// Met le plan en pause jusqu'à [pUntil].
  Future<void> pausePlan(DateTime pUntil) async {
    _pausedUntil = pUntil;
    await _pauseStore?.save(pUntil);
    notifyListeners();
  }

  /// Rend la main au plan tout de suite.
  Future<void> resumePlan() async {
    _pausedUntil = null;
    await _pauseStore?.save(null);
    notifyListeners();
  }

  /// Relit la pause : le service d'arrière-plan et l'appli écrivent le même fichier.
  Future<void> _reloadPause() async {
    if (_pauseStore != null) {
      _pausedUntil = await _pauseStore.load();
    }
  }

  Future<void> _saveGoals(List<ReadyGoal> pGoals) async {
    _goals = pGoals;
    await _goalStore?.save(pGoals);
    notifyListeners();
  }

  /// Ajoute un objectif et range ceux, ponctuels, qui sont passés.
  Future<void> addGoal(ReadyGoal pGoal, DateTime pNow) => _saveGoals([
    for (final vGoal in _goals)
      if (!vGoal.isOver(pNow)) vGoal,
    pGoal,
  ]);

  Future<void> removeGoal(int pId) => _saveGoals([
    for (final vGoal in _goals)
      if (vGoal.id != pId) vGoal,
  ]);

  /// Relevés de la pièce de la clim [pHost], vides sans capteur lié.
  List<Reading> readingsOfHost(String pHost) {
    final vUnit = _ac.units.where((pUnit) => pUnit.host == pHost).firstOrNull;
    final vSensor = vUnit == null
        ? null
        : _sensors.sensors.where((pSensor) => pSensor.name == vUnit.sensorName).firstOrNull;

    return vSensor?.readings ?? const [];
  }

  /// Coups de chaud en cours : les objectifs, puis ceux que l'on a lancés, qui l'emportent.
  Map<String, Boost> _activeBoosts(DateTime pNow) => activeBoosts([
    ...goalBoosts(pGoals: _goals, pReadingsOf: readingsOfHost, pNow: pNow),
    ...boosts,
  ], pNow);

  Future<void> _save(PlanSettings pSettings) async {
    final vChanges = settingChanges(_settings, pSettings);
    _settings = pSettings;
    await _store.save(pSettings);
    for (final vKind in vChanges) {
      await _journal?.add(vKind);
    }
    notifyListeners();
  }

  /// Éteint toutes les clims locales allumées au dernier état lu (bouton d'une notification).
  Future<void> switchOffAc() async {
    await _ac.refresh();
    for (final vUnit in _ac.units) {
      if (_ac.statusOf(vUnit.host)?.state?.control.power ?? false) {
        await _ac.setPower(vUnit.host, pOn: false);
      }
    }
  }

  /// Enregistre la pièce, qui remplace celle de la même climatisation.
  Future<void> setRoom(Room pRoom) => _save(
    PlanSettings(
      rooms: [
        for (final vRoom in rooms)
          if (vRoom.acHost != pRoom.acHost) vRoom,
        pRoom,
      ],
      rules: rules,
      vacation: vacation,
      calendar: calendar,
      stoveColdBelow: stoveColdBelow,
      humidityAlertAt: humidityAlertAt,
      boosts: boosts,
    ),
  );

  /// Retire la pièce de cette clim : le plan ne la pilote plus.
  Future<void> removeRoom(String pHost) => _save(
    PlanSettings(
      rooms: [
        for (final vRoom in rooms)
          if (vRoom.acHost != pHost) vRoom,
      ],
      rules: rules,
      vacation: vacation,
      calendar: calendar,
      stoveColdBelow: stoveColdBelow,
      humidityAlertAt: humidityAlertAt,
      boosts: boosts,
    ),
  );

  /// Met la clim dans le plan avec le planning de départ, ou l'en retire.
  Future<void> setInPlan(String pHost, {required bool pInPlan}) {
    if (!pInPlan) {
      return removeRoom(pHost);
    }

    return roomOf(pHost) != null
        ? Future.value()
        : setRoom(Room(acHost: pHost, schedule: defaultSchedule));
  }

  /// Remplace le planning d'une pièce, en gardant ses températures souhaitées.
  Future<void> setSchedule(String pHost, List<ScheduleSlot> pSlots) {
    final vRoom = roomOf(pHost);

    return setRoom(
      Room(acHost: pHost, targets: vRoom?.targets ?? const RoomTargets(), schedule: pSlots),
    );
  }

  Future<void> setRules(List<AutoRule> pRules) => _save(
    PlanSettings(
      rooms: rooms,
      rules: pRules,
      vacation: vacation,
      calendar: calendar,
      stoveColdBelow: stoveColdBelow,
      humidityAlertAt: humidityAlertAt,
      boosts: boosts,
    ),
  );

  /// Règle le mode vacances, ou le retire avec null.
  Future<void> setVacation(VacationMode? pVacation) => _save(
    PlanSettings(
      rooms: rooms,
      rules: rules,
      vacation: pVacation,
      calendar: calendar,
      stoveColdBelow: stoveColdBelow,
      humidityAlertAt: humidityAlertAt,
      boosts: boosts,
    ),
  );

  /// Remplace le calendrier de la maison.
  Future<void> setCalendar(HouseCalendar pCalendar) => _save(
    PlanSettings(
      rooms: rooms,
      rules: rules,
      vacation: vacation,
      calendar: pCalendar,
      stoveColdBelow: stoveColdBelow,
      humidityAlertAt: humidityAlertAt,
      boosts: boosts,
    ),
  );

  /// Règle le seuil de froid sous lequel la clim chauffe en plus du poêle : borné et arrondi au
  /// demi-degré.
  Future<void> setStoveColdBelow(double pValue) {
    final vValue = (pValue.clamp(stoveColdMin, stoveColdMax) * 2).round() / 2;

    return _save(
      PlanSettings(
        rooms: rooms,
        rules: rules,
        vacation: vacation,
        calendar: calendar,
        stoveColdBelow: vValue,
        humidityAlertAt: humidityAlertAt,
        boosts: boosts,
      ),
    );
  }

  /// Règle le seuil d'humidité des alertes : borné et arrondi au pour cent.
  Future<void> setHumidityAlertAt(double pValue) {
    final vValue = pValue.clamp(humidityAlertMin, humidityAlertMax).roundToDouble();

    return _save(
      PlanSettings(
        rooms: rooms,
        rules: rules,
        vacation: vacation,
        calendar: calendar,
        stoveColdBelow: stoveColdBelow,
        boosts: boosts,
        humidityAlertAt: vValue,
      ),
    );
  }

  /// Lance un coup de chaud dans la pièce de la clim [pHost] : [pTemp] °C pendant [pMinutes]
  /// minutes. Un coup de chaud déjà en cours sur cette clim est remplacé, les finis sont retirés.
  Future<void> startBoost(
    String pHost,
    BoostKind pKind,
    double pTemp,
    int pMinutes,
    DateTime pNow,
  ) {
    final vTemp = (pTemp.clamp(boostMinTemp, boostMaxTemp) * 2).round() / 2;
    final vMinutes = pMinutes.clamp(boostMinMinutes, boostMaxFor(pKind)).toInt();
    final vKept = liveBoosts(boosts, pNow).where((pBoost) => pBoost.host != pHost);

    return _save(
      PlanSettings(
        rooms: rooms,
        rules: rules,
        vacation: vacation,
        calendar: calendar,
        stoveColdBelow: stoveColdBelow,
        humidityAlertAt: humidityAlertAt,
        boosts: [
          ...vKept,
          Boost(
            host: pHost,
            kind: pKind,
            temp: vTemp,
            until: pNow.add(Duration(minutes: vMinutes)),
          ),
        ],
      ),
    );
  }

  /// Arrête le coup de chaud de la clim [pHost] ; le planning reprend au prochain tour.
  Future<void> stopBoost(String pHost) => _save(
    PlanSettings(
      rooms: rooms,
      rules: rules,
      vacation: vacation,
      calendar: calendar,
      stoveColdBelow: stoveColdBelow,
      humidityAlertAt: humidityAlertAt,
      boosts: [
        for (final vBoost in boosts)
          if (vBoost.host != pHost) vBoost,
      ],
    ),
  );

  /// Lance la nuit : chaque pièce prend sa température « nuit » jusqu'au prochain réveil.
  Future<void> startNight(DateTime pNow) {
    final vNight = nightBoosts(rooms, pNow);
    final vHosts = {for (final vBoost in vNight) vBoost.host};
    final vKept = liveBoosts(boosts, pNow).where((pBoost) => !vHosts.contains(pBoost.host));

    return _save(
      PlanSettings(
        rooms: rooms,
        rules: rules,
        vacation: vacation,
        calendar: calendar,
        stoveColdBelow: stoveColdBelow,
        humidityAlertAt: humidityAlertAt,
        boosts: [...vKept, ...vNight],
      ),
    );
  }

  /// Annule la nuit : les pièces reprennent leur planning.
  Future<void> stopNight(DateTime pNow) => _save(
    PlanSettings(
      rooms: rooms,
      rules: rules,
      vacation: vacation,
      calendar: calendar,
      stoveColdBelow: stoveColdBelow,
      humidityAlertAt: humidityAlertAt,
      boosts: [
        for (final vBoost in liveBoosts(boosts, pNow))
          if (vBoost.kind != BoostKind.night) vBoost,
      ],
    ),
  );

  /// Programme le réveil en douceur de la pièce de la clim [pHost] pour l'heure [pWake], à
  /// [pTemp] °C. Remplace ce qui était prévu sur cette clim.
  Future<void> scheduleWake(String pHost, DateTime pWake, double pTemp, DateTime pNow) => _save(
    PlanSettings(
      rooms: rooms,
      rules: rules,
      vacation: vacation,
      calendar: calendar,
      stoveColdBelow: stoveColdBelow,
      humidityAlertAt: humidityAlertAt,
      boosts: [
        for (final vBoost in liveBoosts(boosts, pNow))
          if (vBoost.host != pHost) vBoost,
        wakeBoost(pHost, pWake, pTemp),
      ],
    ),
  );

  /// Programme plusieurs réveils d'un coup : chaque [pWakes] remplace ce qui était prévu sur sa
  /// clim, les autres coups de chaud restent.
  Future<void> scheduleWakes(List<Boost> pWakes, DateTime pNow) => _save(
    PlanSettings(
      rooms: rooms,
      rules: rules,
      vacation: vacation,
      calendar: calendar,
      stoveColdBelow: stoveColdBelow,
      humidityAlertAt: humidityAlertAt,
      boosts: [
        for (final vBoost in liveBoosts(boosts, pNow))
          if (!pWakes.any((pWake) => pWake.host == vBoost.host)) vBoost,
        ...pWakes,
      ],
    ),
  );

  /// Annule les réveils en douceur programmés.
  Future<void> cancelWake(DateTime pNow) => _save(
    PlanSettings(
      rooms: rooms,
      rules: rules,
      vacation: vacation,
      calendar: calendar,
      stoveColdBelow: stoveColdBelow,
      humidityAlertAt: humidityAlertAt,
      boosts: [
        for (final vBoost in liveBoosts(boosts, pNow))
          if (vBoost.kind != BoostKind.wake) vBoost,
      ],
    ),
  );

  final Map<String, String> _lastSkips = {};
  final Map<String, String> _lastOnectaSkips = {};

  /// Écrit dans le journal détaillé pourquoi le plan n'a rien envoyé à chaque clim, une seule fois
  /// par motif : la ligne revient quand le motif change ou après une commande envoyée.
  Future<void> _noteSkips(
    List<PlanSkip> pSkips,
    String Function(String) pLabel,
    Map<String, String> pKnown,
  ) async {
    final vNow = {for (final vSkip in pSkips) vSkip.host: vSkip};
    pKnown.removeWhere((pHost, _) => !vNow.containsKey(pHost));
    for (final vSkip in vNow.values) {
      if (pKnown[vSkip.host] == vSkip.kind) {
        continue;
      }
      pKnown[vSkip.host] = vSkip.kind;
      await _ac.detail?.note('plan', '${pLabel(vSkip.host)} : ${vSkip.text}');
    }
  }

  String _unitLabel(String pHost) {
    final vName = _ac.units.where((pUnit) => pUnit.host == pHost).firstOrNull?.name;

    return vName ?? maskHost(pHost);
  }

  /// Coup de chaud en cours sur la clim [pHost] à l'instant [pNow], s'il y en a un.
  Boost? boostOf(String pHost, DateTime pNow) => _activeBoosts(pNow)[pHost];

  /// Évalue le plan à l'instant [pNow], envoie les commandes et renvoie les alertes qui viennent
  /// d'apparaître. Les états des climatisations doivent être à jour (voir [AcController.refresh]).
  Future<List<SensorAlert>> tick(DateTime pNow) async {
    final vUnits = _ac.units;
    final vControls = <String, DaikinControl>{};
    final vOutdoors = <String, double>{};
    for (final vUnit in vUnits) {
      final vState = _ac.statusOf(vUnit.host)?.state;
      if (vState != null) {
        vControls[vUnit.host] = vState.control;
        final vOutdoor = vState.sensors.outdoorTemp;
        if (vOutdoor != null) {
          vOutdoors[vUnit.host] = vOutdoor;
        }
      }
    }
    final vSkips = <PlanSkip>[];
    final vResult = evaluatePlan(
      pRooms: rooms,
      pRules: rules,
      pVacation: vacation,
      pCalendar: calendar,
      pUnits: vUnits,
      pSensors: _sensors.sensors,
      pControls: vControls,
      pNow: pNow,
      pOutdoors: vOutdoors,
      pLastRuns: _lastRuns,
      pWindowSince: _windowSince,
      pStoveRunning: stoveRunning,
      pStoveColdBelow: stoveColdBelow,
      pBoosts: _activeBoosts(pNow),
      pOffPeak: _ac.runs.offPeak,
      pSkips: vSkips,
    );
    for (final vHost in vResult.windowHosts) {
      _windowSince[vHost] = pNow;
    }
    _applied = [];
    await _reloadPause();
    final vPaused = isPaused(pNow);
    if (vPaused && vResult.commands.isNotEmpty) {
      for (final vCommand in vResult.commands) {
        vSkips.add(
          PlanSkip(
            host: vCommand.host,
            kind: 'pause',
            text:
                'commande retenue par la pause manuelle : ${planWhyText(vCommand.reason, vCommand.roomTemp, vCommand.control.power ? vCommand.control.setpointDegrees : null, pDetail: vCommand.detail)}',
          ),
        );
      }
    }
    // L'appli et le service écrivent dans le même historique : on le relit avant de décider
    await _ac.commands?.load();
    final vHistory = _ac.commands?.history ?? const <CommandEntry>[];
    final vToSend = <PlanCommand>[];
    for (final vCommand in vPaused ? const <PlanCommand>[] : vResult.commands) {
      final vHeldUntil =
          vCommand.reason == PlanReason.windowOpen || vCommand.reason == PlanReason.vacation
          ? null
          : externalHoldUntil(vHistory, 'clim ${maskHost(vCommand.host)}', pNow);
      if (vHeldUntil == null) {
        vToSend.add(vCommand);
      } else {
        vSkips.add(
          PlanSkip(
            host: vCommand.host,
            kind: 'hors-appli',
            text:
                'rien envoyé : clim réglée hors de l\'appli, le plan attend la fin de la pause de 3 h',
          ),
        );
      }
    }
    await _noteSkips(vSkips, _unitLabel, _lastSkips);
    for (final vCommand in vToSend) {
      final vWhy = planWhyText(
        vCommand.reason,
        vCommand.roomTemp,
        vCommand.control.power ? vCommand.control.setpointDegrees : null,
        pSource: vCommand.sensorName == null ? null : 'capteur ${vCommand.sensorName}',
        pDetail: vCommand.detail,
      );
      if (await _ac.apply(vCommand.host, vCommand.control, pWhy: vWhy)) {
        _lastRuns[vCommand.lastRunKey] = pNow;
        _applied.add(vCommand);
      }
    }
    final vCurrent = evaluateAlerts(
      _sensors.sensors,
      pNow,
      pWatched: watched,
      pHumidityLevel: humidityAlertAt,
      pOutdoor: outdoor,
      pLimits: limits,
      pRooms: sensorRoomOf,
    );
    final rFresh = withoutRepeatedSilent(freshAlerts(vCurrent, _knownAlerts), _silentSince, pNow);
    _knownAlerts = {for (final vAlert in vCurrent) vAlert.key};
    notifyListeners();

    return rFresh;
  }

  /// Applique le plan aux clims du cloud Daikin qui ont une pièce : la température de pièce vient du
  /// journal des sondes, les commandes partent par [pOnecta] et ne renvoient que ce qui change.
  /// Renvoie le nombre de commandes envoyées.
  Future<int> tickOnecta(DateTime pNow, OnectaController pOnecta, ProbeStore pProbes) async {
    await _reloadPause();
    if (!pOnecta.connected || pOnecta.clims.isEmpty) {
      return 0;
    }
    if (isPaused(pNow)) {
      await _noteSkips(
        [
          const PlanSkip(
            host: '*',
            kind: 'pause',
            text: 'plan en pause manuelle, aucune clim du cloud n\'est pilotée',
          ),
        ],
        (_) => 'cloud',
        _lastOnectaSkips,
      );

      return 0;
    }
    // L'appli et le service écrivent dans le même historique : on le relit avant de décider
    await pOnecta.commands?.load();
    final vHeld = manuallyHeldClims(pOnecta.commands?.history ?? const [], pNow);
    final vOnectaSkips = <PlanSkip>[
      for (final vClim in pOnecta.clims)
        if (vHeld.contains(vClim.name))
          PlanSkip(
            host: onectaHostOf(vClim),
            kind: 'pause-clim',
            text: 'rien envoyé : réglage manuel récent, le plan attend la fin de la pause de 3 h',
          ),
    ];
    final vActions = evaluateOnectaPlan(
      pRooms: rooms,
      pClims: [
        for (final vClim in pOnecta.clims)
          if (!vHeld.contains(vClim.name)) vClim,
      ],
      pProbes: await pProbes.load(),
      pNow: pNow,
      pVacation: vacation,
      pCalendar: calendar,
      pLastRuns: _lastRuns,
      pBoosts: _activeBoosts(pNow),
      pOffPeak: _ac.runs.offPeak,
      pStoveRunning: stoveRunning,
      pStoveColdBelow: stoveColdBelow,
      pRules: rules,
      pSensors: _sensors.sensors,
      pSensorLinks: pOnecta.sensorLinks,
      pSkips: vOnectaSkips,
    );
    await _noteSkips(vOnectaSkips, (pHost) {
      final vClim = pOnecta.clims.where((pClim) => onectaHostOf(pClim) == pHost).firstOrNull;

      return vClim?.name ?? pHost;
    }, _lastOnectaSkips);
    var rSent = 0;
    for (final vAction in vActions) {
      final vCount = await pOnecta.apply(
        vAction.clim,
        pOn: vAction.power,
        pMode: vAction.mode,
        pSetpoint: vAction.setpoint,
        pSource: CommandSource.plan,
        pWhy: vAction.why,
      );
      if (vCount != null) {
        rSent += vCount;
        _lastRuns[vAction.lastRunKey] = pNow;
      }
    }

    return rSent;
  }
}
