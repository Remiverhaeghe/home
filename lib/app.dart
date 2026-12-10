import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'background/alert_delivery.dart';
import 'background/alert_notifier.dart';
import 'background/background_control.dart';
import 'l10n/gen/app_localizations.dart';
import 'state/ac_controller.dart';
import 'state/clim_timer_runner.dart';
import 'state/plan_controller.dart';
import 'state/house_controller.dart';
import 'logic/alerts.dart';
import 'logic/house_plan.dart';
import 'state/house_plan_controller.dart';
import 'state/scene_scheduler.dart';
import 'storage/clim_timer_store.dart';
import 'storage/scene_runs_store.dart';
import 'state/plan_devices.dart';
import 'logic/plan_devices.dart';
import 'logic/plan_scenes.dart';
import 'state/place_list_controller.dart';
import 'ble/tp357_link.dart';
import 'ble/xiaomi_link.dart';
import 'logic/ac_units.dart';
import 'logic/appearance.dart';
import 'logic/dashboard_prefs.dart';
import 'logic/house.dart';
import 'logic/onecta.dart';
import 'logic/probes.dart';
import 'logic/room_link.dart';
import 'logic/sensor_drift.dart';
import 'logic/units.dart';
import 'state/appearance_controller.dart';
import 'state/command_log.dart';
import 'state/list_prefs_controller.dart';
import 'state/drying_controller.dart';
import 'state/site_budget_controller.dart';
import 'state/notes_controller.dart';
import 'storage/seen_news_store.dart';
import 'state/onecta_controller.dart';
import 'state/pellet_controller.dart';
import 'state/probe_recorder.dart';
import 'storage/probe_store.dart';
import 'storage/backup_files.dart';
import 'state/weather_controller.dart';
import 'state/relay_controller.dart';
import 'state/exchange_reader.dart';
import 'state/sensors_controller.dart';
import 'state/native_actions.dart';
import 'storage/background_files.dart';
import 'storage/native_inbox.dart';
import 'storage/detail_log.dart';
import 'storage/settings_journal.dart';
import 'state/access_controls.dart';
import 'ui/place_list_scope.dart';
import 'ui/lock_screen.dart';
import 'storage/error_log_store.dart';
import 'logic/demo.dart';
import 'storage/house_store.dart';
import 'storage/sensor_store.dart';
import 'ui/first_run_screen.dart';
import 'state/dashboard_prefs_controller.dart';
import 'state/window_rules_controller.dart';
import 'ui/app_shell.dart';
import 'ui/dashboard_screen.dart';
import 'ui/heating_entries.dart';
import 'ui/icon_badge.dart';
import 'ui/rooms_screen.dart';
import 'ui/menu_screens.dart';
import 'ui/sensors_screen.dart';
import 'ui/settings_screen.dart';
import 'ui/theme.dart';
import 'ui/units_scope.dart';

class HomeApp extends StatefulWidget {
  const HomeApp({
    super.key,
    required this.controller,
    this.acController,
    this.planController,
    this.relayController,
    this.pelletController,
    this.onectaController,
    this.errorLog,
    this.detailLog,
    this.settingsJournal,
    this.access,
    this.houseController,
    this.housePlan,
    this.placeList,
    this.weatherController,
    this.backupFiles,
    this.appearance,
    this.notes,
    this.drying,
    this.budget,
    this.pinRoom,
    this.listPrefs,
    this.commandLog,
    this.seenNews,
    this.onRestored,
    this.notifier,
    this.background,
    this.files,
    this.nativeInbox,
    this.sceneRuns,
    this.climTimers,
    this.climTimerRuns,
    this.link,
    this.xiaomiLink,
    this.probeStore,
    this.firstRun = false,
    this.startTab = 0,
    this.dashboardPrefs,
    this.windowRules,
    this.clock = DateTime.now,
  });

  final SensorsController controller;

  /// Onglet ouvert au démarrage : 0 accueil, 1 capteurs, 2 réglages.
  final int startTab;

  /// Blocs de l'accueil et leur ordre ; sans lui, tous les blocs.
  final DashboardPrefsController? dashboardPrefs;

  /// Seuils de détection d'une fenêtre ouverte, réglés dans Réglages.
  final WindowRulesController? windowRules;
  final AcController? acController;
  final PlanController? planController;

  /// Garage et Velux à relais Wi-Fi.
  final RelayController? relayController;
  final PelletController? pelletController;

  /// Compte Daikin Onecta : le retour de la connexion arrive par un lien de l'appli.
  final OnectaController? onectaController;
  final ErrorLogStore? errorLog;
  final DetailLog? detailLog;
  final SettingsJournal? settingsJournal;

  /// Code d'accès et lecture seule.
  final AccessControls? access;
  final HouseController? houseController;
  final HousePlanController? housePlan;
  final PlaceListController? placeList;
  final WeatherController? weatherController;
  final BackupFiles? backupFiles;

  /// Thème et taille du texte ; sans lui, thème sombre et texte normal.
  final AppearanceController? appearance;
  final NotesController? notes;
  final DryingController? drying;
  final SiteBudgetController? budget;

  /// Épingle un raccourci de pièce sur l'écran d'accueil ; sans lui, pas de bouton.
  final Future<bool> Function(String pRoom)? pinRoom;

  /// Tri, filtre et favoris de la liste des capteurs.
  final ListPrefsController? listPrefs;

  /// Historique des commandes envoyées.
  final CommandLog? commandLog;

  /// Nouveautés déjà montrées, pour la carte « Nouveautés » de la liste.
  final SeenNewsStore? seenNews;
  final Future<void> Function()? onRestored;

  /// Notifications d'alerte ; sans elles, les alertes restent visibles dans l'écran Pilotage.
  final AlertNotifier? notifier;

  /// Service de relevé en arrière-plan et fichiers qu'il partage avec l'appli.
  final BackgroundControl? background;
  final BackgroundFiles? files;

  /// Demandes du widget, de la tuile et des raccourcis Android, lues au retour dans l'appli.
  final NativeInbox? nativeInbox;

  /// Dernières exécutions des scènes à heure fixe ; sans lui, l'appli ne les joue pas.
  final SceneRunsStore? sceneRuns;

  /// Programmations horaires des clims et leurs dernières exécutions.
  final ClimTimerStore? climTimers;
  final SceneRunsStore? climTimerRuns;

  /// Liaison Bluetooth ; remplacée par une fausse dans les tests.
  final Tp357Link? link;
  final XiaomiLink? xiaomiLink;

  /// Journal des sondes du poêle et des clims.
  final ProbeStore? probeStore;

  /// Montrer la présentation du premier lancement avant l'écran des capteurs.
  final bool firstRun;

  /// Heure de l'appli, pour le thème horaire ; remplacée dans les tests.
  final DateTime Function() clock;

  @override
  State<HomeApp> createState() => _HomeAppState();
}

/// Intervalle entre deux passages du plan tant que l'appli est ouverte.
const planInterval = Duration(minutes: 5);

class _HomeAppState extends State<HomeApp> with WidgetsBindingObserver {
  /// Écouté à la place du contrôleur d'apparence quand il n'y en a pas.
  final _noAppearance = ValueNotifier<int>(0);

  /// Pièces demandées par un lien : raccourci épinglé, lu au démarrage et quand l'appli est déjà ouverte.
  final _roomLinks = ValueNotifier<RoomRequest?>(null);

  Timer? _planTimer;
  Timer? _themeTimer;
  late var _showFirstRun = widget.firstRun;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final vStartLink = WidgetsBinding.instance.platformDispatcher.defaultRouteName;
    unawaited(widget.onectaController?.handleLink(vStartLink));
    final vStartRoom = roomFromLink(vStartLink);
    if (vStartRoom != null) {
      _roomLinks.value = RoomRequest(vStartRoom);
    }
    widget.appearance?.addListener(_planThemeSwitch);
    _planThemeSwitch();
    _syncPending();
    unawaited(_readExchange());
    if (widget.acController != null && widget.planController != null) {
      _planTimer = Timer.periodic(planInterval, (_) => unawaited(_runPlan()));
      unawaited(_runPlan());
    }
  }

  /// Maison fictive en mémoire : rien n'est écrit dans les fichiers de l'appli.
  Future<void> _openDemo(BuildContext pContext) async {
    final vSensors = SensorsController(
      MemorySensorStore(demoSensors(DateTime.now().subtract(const Duration(days: 3)))),
    );
    await vSensors.load();
    final vHouse = HouseController(MemoryHouseStore(demoHouse()));
    await vHouse.load();
    if (!pContext.mounted) {
      return;
    }
    final vBanner = AppLocalizations.of(pContext).firstRunDemoBanner;
    await Navigator.of(pContext).push(
      MaterialPageRoute<void>(
        builder: (_) => Banner(
          message: vBanner,
          location: BannerLocation.topEnd,
          child: SensorsScreen(controller: vSensors, houseController: vHouse),
        ),
      ),
    );
  }

  Widget _firstRunScreen(BuildContext pContext) => FirstRunScreen(
    onDemo: () => unawaited(_openDemo(pContext)),
    onDone: (pReminders) async {
      final vFiles = widget.files;
      if (vFiles != null) {
        if (pReminders.isNotEmpty) {
          await vFiles.saveReminders([...await vFiles.loadReminders(), ...pReminders]);
        }
        await vFiles.markFirstRunDone();
      }
      if (mounted) {
        setState(() => _showFirstRun = false);
      }
    },
  );

  /// Relit les climatisations puis applique le plan.
  Future<void> _runPlan() async {
    final vNow = DateTime.now();
    await _applyNativeActions(vNow);
    // Le service d'arrière-plan s'efface tant que l'appli se signale
    await widget.files?.markAppOpen(vNow);
    final vFiles = widget.files;
    if (vFiles != null) {
      widget.planController!.watched = {
        for (final vDevice in await vFiles.loadFollowed()) vDevice.name,
      };
    }
    final vHouse = widget.houseController?.house;
    if (vHouse != null) {
      widget.planController!.outdoor = {
        for (final vEntry in vHouse.places.entries)
          if (vEntry.value.outdoor) vEntry.key,
      };
      widget.planController!.limits = sensorLimits(vHouse);
      widget.planController!.sensorRoomOf = sensorRooms(vHouse);
    }
    final vPellet = widget.pelletController;
    if (vPellet != null) {
      final vOn = await vPellet.refreshAndStopIfAway(widget.planController!.vacation, vNow);
      widget.planController!.stoveRunning = vOn;
    }
    await widget.acController!.refresh();
    final vProbes = widget.probeStore;
    if (vProbes != null) {
      await recordProbes(pStore: vProbes, pAc: widget.acController!, pPellet: vPellet, pNow: vNow);
    }
    final vFresh = await widget.planController!.tick(vNow);
    final vOnecta = widget.onectaController;
    if (vOnecta != null && vProbes != null) {
      await widget.planController!.tickOnecta(vNow, vOnecta, vProbes);
    }
    await _runDueScenes(vNow);
    await _runDueClimTimers(vNow);
    final vRelayAlerts =
        await widget.relayController?.handleAway(
          pAway: widget.planController!.vacation?.isActiveAt(vNow) ?? false,
        ) ??
        const <SensorAlert>[];
    final vAlerts = [...vFresh, ...vRelayAlerts];
    final vNotifier = widget.notifier;
    if (vFiles != null && vNotifier != null) {
      await deliverAlerts(pFiles: vFiles, pNotifier: vNotifier, pAlerts: vAlerts, pNow: vNow);
    } else {
      await vNotifier?.show(vAlerts);
    }
  }

  /// Joue les scènes à heure fixe arrivées à échéance ; une scène perdue ne doit pas gêner le plan.
  Future<void> _runDueScenes(DateTime pNow) async {
    final vStore = widget.sceneRuns;
    final vPlan = widget.housePlan?.plan;
    if (vStore == null || vPlan == null) {
      return;
    }
    try {
      await runDueScenes(pPlan: vPlan, pStore: vStore, pNow: pNow, pRun: _runRoomScene);
    } on Object {
      // Rejouée au tour suivant si elle n'a pas été notée
    }
  }

  /// Joue les programmations horaires des clims arrivées à échéance ; une qui échoue ne gêne pas le plan.
  Future<void> _runDueClimTimers(DateTime pNow) async {
    final vStore = widget.climTimers;
    final vRuns = widget.climTimerRuns;
    if (vStore == null || vRuns == null) {
      return;
    }
    try {
      await runDueClimTimers(
        pTimers: await vStore.load(),
        pRuns: vRuns,
        pNow: pNow,
        pRun: (pTimer) =>
            applyClimTimer(pTimer, ac: widget.acController, onecta: widget.onectaController),
      );
    } on Object {
      // Notée avant d'être jouée : pas rejouée en boucle
    }
  }

  PlanCommands _commands() => PlanCommands(
    ac: widget.acController,
    onecta: widget.onectaController,
    pellet: widget.pelletController,
    relays: widget.relayController,
  );

  Listenable _devicesLive() => Listenable.merge([
    widget.controller,
    ?widget.acController,
    ?widget.onectaController,
    ?widget.pelletController,
    ?widget.relayController,
  ]);

  List<PlanDeviceInfo> _deviceInfos() => planDeviceInfos(
    sensors: widget.controller.sensors,
    ac: widget.acController,
    onecta: widget.onectaController,
    pellet: widget.pelletController,
    relays: widget.relayController,
    house: widget.houseController?.house ?? const House(),
  );

  /// Actions rapides : éteint les clims et le poêle en marche, comme « Tout éteindre » du plan.
  Future<int> _allOff() {
    final vCommands = _commands();

    return vCommands.powerAll([
      for (final vInfo in runningHeaters(_deviceInfos()))
        if (vCommands.canPower(vInfo)) vInfo,
    ], on: false);
  }

  /// Actions rapides : joue la scène d'une pièce sur les appareils posés dans cette pièce.
  Future<int> _runRoomScene(String pRoom, PlanScene pScene) {
    final vPlan = widget.housePlan?.plan ?? const HousePlan();

    return runRoomScene(_commands(), vPlan, _deviceInfos(), pRoom, pScene);
  }

  SensorsScreen _sensorsScreen({Widget? devicesTop}) => SensorsScreen(
    deviceInfos: _deviceInfos,
    commands: _commands(),
    live: _devicesLive(),
    dashboardPrefs: widget.dashboardPrefs,
    devicesTop: devicesTop,
    controller: widget.controller,
    xiaomiLink: widget.xiaomiLink,
    acController: widget.acController,
    planController: widget.planController,
    relayController: widget.relayController,
    pelletController: widget.pelletController,
    onectaController: widget.onectaController,
    probeStore: widget.probeStore,
    notifier: widget.notifier,
    errorLog: widget.errorLog,
    detailLog: widget.detailLog,
    settingsJournal: widget.settingsJournal,
    access: widget.access,
    houseController: widget.houseController,
    housePlan: widget.housePlan,
    placeList: widget.placeList,
    weatherController: widget.weatherController,
    backupFiles: widget.backupFiles,
    appearance: widget.appearance,
    notes: widget.notes,
    drying: widget.drying,
    budget: widget.budget,
    pinRoom: widget.pinRoom,
    roomLinks: _roomLinks,
    listPrefs: widget.listPrefs,
    commandLog: widget.commandLog,
    seenNews: widget.seenNews,
    onRestored: widget.onRestored,
    background: widget.background,
    files: widget.files,
    clock: widget.clock,
    menuButton: false,
  );

  @override
  void dispose() {
    _planTimer?.cancel();
    _themeTimer?.cancel();
    widget.appearance?.removeListener(_planThemeSwitch);
    WidgetsBinding.instance.removeObserver(this);
    _roomLinks.dispose();
    super.dispose();
  }

  /// Thème horaire : redessine l'appli à 7 h et à 20 h. Sans ce thème, aucun minuteur ne tourne.
  void _planThemeSwitch() {
    _themeTimer?.cancel();
    _themeTimer = null;
    if (widget.appearance?.settings.theme != ThemeChoice.schedule) {
      return;
    }
    _themeTimer = Timer(
      untilNextThemeSwitch(widget.clock(), pWhere: widget.houseController?.house.location) +
          const Duration(seconds: 1),
      () {
        if (mounted) {
          setState(() {});
        }
        _planThemeSwitch();
      },
    );
  }

  /// Un lien de pièce reçu pendant que l'appli est ouverte ; les autres routes suivent leur cours.
  @override
  Future<bool> didPushRouteInformation(RouteInformation pInformation) async {
    final vLink = pInformation.uri.toString();
    if (await (widget.onectaController?.handleLink(vLink) ?? Future.value(false))) {
      return true;
    }
    final vRoom = roomFromLink(vLink);
    if (vRoom == null) {
      return super.didPushRouteInformation(pInformation);
    }
    _roomLinks.value = RoomRequest(vRoom);

    return true;
  }

  /// Les relevés pris en arrière-plan sont rangés à l'ouverture et à chaque retour dans l'appli.
  @override
  void didChangeAppLifecycleState(AppLifecycleState pState) {
    if (pState == AppLifecycleState.paused) {
      widget.access?.lock.paused();
    }
    if (pState == AppLifecycleState.resumed) {
      widget.access?.lock.resumed();
      _syncPending();
      unawaited(_readExchange());
      unawaited(_applyNativeActions(DateTime.now()));
      unawaited(_refreshOnResume());
    }
  }

  /// Applique les demandes faites depuis l'extérieur de l'appli : absent, retour, éteindre les clims,
  /// rappel d'aération.
  Future<void> _applyNativeActions(DateTime pNow) async {
    final vInbox = widget.nativeInbox;
    final vPlan = widget.planController;
    if (vInbox == null || vPlan == null) {
      return;
    }
    try {
      await applyNativeActions(
        pInbox: vInbox,
        pPlan: vPlan,
        pNow: pNow,
        pOnecta: widget.onectaController,
        pFiles: widget.files,
      );
    } on Object {
      // Une demande perdue ne doit jamais gêner l'appli
    }
  }

  /// Relit le dossier d'échange (relevés et alertes d'un téléphone relais) quand l'utilisateur l'a
  /// voulu. La lecture note elle-même ses échecs.
  Future<void> _readExchange() async {
    final vFiles = widget.files;
    if (vFiles == null || !await vFiles.exchangeReadEnabled()) {
      return;
    }
    try {
      await readExchangeFolder(
        pFiles: vFiles,
        pSensors: widget.controller,
        pNow: DateTime.now(),
        pNotifier: widget.notifier,
        pDetail: widget.detailLog,
      );
    } on Object {
      // Le dossier d'échange ne doit jamais gêner l'appli
    }
  }

  /// Au retour dans l'appli, relève les capteurs à portée si la dernière relève date. Seulement
  /// quand des capteurs sont suivis en arrière-plan : l'accord Bluetooth est alors déjà donné.
  Future<void> _refreshOnResume() async {
    final vFiles = widget.files;
    if (vFiles == null || (await vFiles.loadFollowed()).isEmpty) {
      return;
    }
    try {
      await widget.controller.refreshIfStale(
        widget.link ?? BleTp357Link(),
        DateTime.now(),
        pDetail: widget.detailLog,
      );
    } on Object {
      // Bluetooth coupé : la relève manuelle reste possible
    }
  }

  void _syncPending() {
    final vFiles = widget.files;
    if (vFiles != null) {
      unawaited(widget.controller.syncPending(vFiles.takePending));
    }
  }

  @override
  Widget build(BuildContext pContext) => ListenableBuilder(
    listenable: widget.appearance ?? _noAppearance,
    builder: (pContext, _) => _app(widget.appearance?.settings ?? const AppearanceSettings()),
  );

  /// Devant l'appli : l'écran de code tant qu'elle est verrouillée, et le bandeau de lecture seule.
  Widget _guarded(Widget pChild) {
    final vAccess = widget.access;
    if (vAccess == null) {
      return pChild;
    }

    return ListenableBuilder(
      listenable: Listenable.merge([vAccess.lock, vAccess.readOnly]),
      builder: (pContext, _) {
        if (vAccess.lock.locked) {
          return LockScreen(controller: vAccess.lock);
        }
        if (!vAccess.readOnly.on) {
          return pChild;
        }

        return Column(
          children: [
            Expanded(child: pChild),
            Material(
              color: Theme.of(pContext).colorScheme.secondaryContainer,
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: Text(
                    AppLocalizations.of(pContext).readOnlyBanner,
                    key: const Key('read-only-banner'),
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _app(AppearanceSettings pLook) => MaterialApp(
    onGenerateTitle: (pContext) => AppLocalizations.of(pContext).appTitle,
    theme: buildTheme(pBrightness: Brightness.light, pContrast: pLook.highContrast),
    darkTheme: buildTheme(pContrast: pLook.highContrast),
    themeMode: switch (pLook.theme) {
      ThemeChoice.system => ThemeMode.system,
      ThemeChoice.light => ThemeMode.light,
      ThemeChoice.dark => ThemeMode.dark,
      ThemeChoice.schedule =>
        isDarkAt(widget.clock(), pWhere: widget.houseController?.house.location)
            ? ThemeMode.dark
            : ThemeMode.light,
    },
    builder: (pContext, pChild) => MediaQuery(
      data: MediaQuery.of(pContext).copyWith(
        textScaler: TextScaler.linear(MediaQuery.textScalerOf(pContext).scale(1) * pLook.textScale),
      ),
      child: UnitsScope(
        units: Units(
          temperature: pLook.temperatureUnit,
          clock12h: pLook.clock12h,
          pLocale: pLook.language.code,
        ),
        child: widget.placeList == null
            ? _guarded(pChild!)
            : PlaceListScope(controller: widget.placeList!, child: _guarded(pChild!)),
      ),
    ),
    locale: Locale(pLook.language.code),
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    supportedLocales: AppLocalizations.supportedLocales,
    // Un lien de pièce n'est pas une route : il est lu à part (`_roomLinks`), l'accueil s'ouvre toujours
    initialRoute: '/',
    home: _showFirstRun
        ? Builder(builder: _firstRunScreen)
        : AppShell(
            startTab: widget.startTab != 0
                ? widget.startTab
                : (widget.dashboardPrefs?.prefs.start ?? StartScreen.home).index,
            rooms: widget.houseController == null
                ? null
                : RoomsScreen(
                    top: Builder(
                      builder: (pContext) => _sensorsScreen().menuTiles(pContext, house: true),
                    ),
                    sensors: widget.controller,
                    house: widget.houseController!,
                    weather: widget.weatherController,
                    saveFile: saveFileDialog,
                    probeStore: widget.probeStore,
                    notes: widget.notes,
                    drying: widget.drying,
                    budget: widget.budget,
                    pinRoom: widget.pinRoom,
                    pickFile: pickTextFile,
                    files: widget.files,
                    ac: widget.acController,
                    pellet: widget.pelletController,
                    plan: widget.housePlan,
                    deviceInfos: _deviceInfos,
                    commands: _commands(),
                    live: _devicesLive(),
                    dashboardPrefs: widget.dashboardPrefs,
                    probeNames: {
                      for (final vUnit in widget.acController?.units ?? const <AcUnit>[])
                        acProbeId(vUnit.host): vUnit.name,
                      for (final vClim in widget.onectaController?.clims ?? const <OnectaClim>[])
                        onectaProbeId(vClim.key): vClim.name,
                      if (widget.pelletController?.stove != null)
                        stoveProbeId: widget.pelletController!.stove!.name,
                    },
                  ),
            home: (_) => DashboardScreen(
              controller: widget.controller,
              houseController: widget.houseController,
              weatherController: widget.weatherController,
              pelletController: widget.pelletController,
              acController: widget.acController,
              budget: widget.budget,
              planController: widget.planController,
              onAllOff: _allOff,
              onScene: _runRoomScene,
              deviceInfos: _deviceInfos,
              commands: _commands(),
              devicesLive: widget.onectaController,
              housePlan: widget.housePlan,
              onOpenPlan: (pContext) => _sensorsScreen().openHousePlan(pContext),
              onSearch: (pContext) => _sensorsScreen().search(pContext),
              roomLinks: _roomLinks,
              prefs: widget.dashboardPrefs,
              clock: widget.clock,
            ),
            menu: Builder(
              builder: (pContext) => _sensorsScreen().menuHub(
                pContext,
                essentials: true,
                settings: SettingsScreen(
                  saveFile: saveFileDialog,
                  errorLog: widget.errorLog,
                  detail: widget.detailLog,
                  files: widget.files,
                  probes: widget.probeStore,
                  settingsJournal: widget.settingsJournal,
                  access: widget.access,
                  windowRules: widget.windowRules,
                  logs: widget.errorLog == null ? null : (_) => logsMenuScreen(_sensorsScreen()),
                ),
              ),
            ),
            sensors: _sensorsScreen(
              devicesTop: Builder(
                builder: (pContext) => Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          AppLocalizations.of(pContext).devicesSensorsSection,
                          style: Theme.of(pContext).textTheme.titleSmall,
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                      child: Card(
                        clipBehavior: Clip.antiAlias,
                        child: ListTile(
                          key: const Key('devices-sensors'),
                          leading: const IconBadge(
                            icon: Icons.thermostat_outlined,
                            color: DeviceTones.sensor,
                          ),
                          title: Text(AppLocalizations.of(pContext).sensorsTitle),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => Navigator.of(
                            pContext,
                          ).push(MaterialPageRoute<void>(builder: (_) => _sensorsScreen())),
                        ),
                      ),
                    ),
                    if (widget.acController != null ||
                        widget.pelletController != null ||
                        widget.onectaController != null)
                      HeatingEntries(
                        sensors: widget.controller,
                        saveFile: saveFileDialog,
                        ac: widget.acController,
                        pellet: widget.pelletController,
                        onecta: widget.onectaController,
                        plan: widget.planController,
                        relays: widget.relayController,
                        house: widget.houseController,
                        notifier: widget.notifier,
                        files: widget.files,
                        climTimers: widget.climTimers,
                      ),
                  ],
                ),
              ),
            ),
          ),
  );
}
