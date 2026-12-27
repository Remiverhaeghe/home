import 'package:flutter/material.dart';
import '../logic/clim_gaps.dart';
import '../background/notify/alert_notifier.dart';
import '../l10n/gen/app_localizations.dart';
import '../background/background_control.dart';
import '../ble/tp357_link.dart';
import '../ble/xiaomi_link.dart';
import '../storage/probe_store.dart';
import '../logic/plan_devices.dart';
import '../logic/climate_exchange.dart';
import '../logic/reading.dart';
import '../storage/detail_log.dart';
import '../storage/settings_journal.dart';
import '../state/access_controls.dart';
import '../storage/error_log_store.dart';
import '../state/ac_controller.dart';
import '../state/plan_controller.dart';
import '../state/dashboard_prefs_controller.dart';
import '../state/plan_devices.dart';
import '../logic/home_indicators.dart';
import '../logic/house.dart';
import '../logic/thermopro_csv.dart';
import '../state/appearance_controller.dart';
import '../state/house_controller.dart';
import '../state/house_plan_controller.dart';
import '../state/place_list_controller.dart';
import '../logic/sensor_list.dart';
import '../state/command_log.dart';
import '../state/list_prefs_controller.dart';
import '../logic/room_link.dart';
import '../logic/room_sheet.dart';
import '../state/drying_controller.dart';
import '../state/site_budget_controller.dart';
import '../state/notes_controller.dart';
import '../storage/seen_news_store.dart';
import '../storage/backup_files.dart';
import '../state/onecta_controller.dart';
import '../state/pellet_controller.dart';
import '../state/weather_controller.dart';
import '../state/relay_controller.dart';
import '../state/sensors_controller.dart';
import '../storage/background_files.dart';
import 'action_label.dart';
import 'battery_icon.dart';
import 'link_light.dart';
import 'file_pickers.dart';
import 'live_screen.dart';
import 'adaptive_cards.dart';
import 'help_button.dart';
import 'home_indicators_strip.dart';
import 'search_screen.dart';
import 'house_screen.dart';
import 'fresh_sensors_card.dart';
import 'list_options_sheet.dart';
import 'sensor_card.dart';
import 'whats_new_card.dart';
import 'room_link_listener.dart';
import 'room_sheet_screen.dart';
import 'sensor_detail_screen.dart';
import 'wall_display.dart';

export 'file_pickers.dart';
export 'sensors_menu.dart';
import 'sensors_menu.dart';

/// Écran unique du premier lot : un capteur par carte, avec le dernier relevé.
class SensorsScreen extends StatelessWidget {
  const SensorsScreen({
    super.key,
    required this.controller,
    this.pickFile = pickTextFile,
    this.pickCsv = pickNamedTextFiles,
    this.saveFile = saveFileDialog,
    this.link,
    this.xiaomiLink,
    this.acController,
    this.planController,
    this.background,
    this.files,
    this.clock = DateTime.now,
    this.menuButton = true,
    this.devicesTop,
    this.wallDisplay,
    this.relayController,
    this.pelletController,
    this.onectaController,
    this.probeStore,
    this.notifier,
    this.houseController,
    this.housePlan,
    this.deviceInfos,
    this.commands,
    this.live,
    this.dashboardPrefs,
    this.placeList,
    this.weatherController,
    this.backupFiles,
    this.appearance,
    this.notes,
    this.drying,
    this.budget,
    this.pinRoom,
    this.roomLinks,
    this.listPrefs,
    this.commandLog,
    this.seenNews,
    this.onRestored,
    this.errorLog,
    this.detailLog,
    this.settingsJournal,
    this.access,
  });

  final SensorsController controller;
  final TextFilePicker pickFile;
  final NamedFilesPicker pickCsv;
  final FileSaver saveFile;

  /// Liaison Bluetooth ; créée à l'ouverture de l'écran des capteurs à portée si absente.
  final Tp357Link? link;

  /// Écoute des capteurs Xiaomi ; sans elle, « Actualiser » ne lit que les ThermoPro.
  final XiaomiLink? xiaomiLink;

  /// Climatisations ; le bouton qui les ouvre n'apparaît que si elles sont fournies.
  final AcController? acController;

  /// Pilotage ; son bouton n'apparaît que si les climatisations et le pilotage sont fournis.
  final PlanController? planController;

  /// Relevé en arrière-plan, transmis à l'écran des capteurs à portée.
  final BackgroundControl? background;
  final BackgroundFiles? files;

  /// Heure de l'appli, transmise aux fiches des capteurs ; les tests la fixent.
  final DateTime Function() clock;

  /// Montre le bouton du menu dans la barre ; l'appli le retire, l'onglet Menu étant à côté.
  final bool menuButton;

  /// Entrées vers les clims, le poêle et le pilotage, en tête de la liste (onglet Appareils).
  final Widget? devicesTop;

  /// Plein écran, paysage et écran allumé de l'affichage mural ; ceux de l'appareil si absent.
  final WallDisplay? wallDisplay;

  /// Garage et Velux ; le bouton qui les ouvre n'apparaît que s'ils sont fournis.
  final RelayController? relayController;
  final PelletController? pelletController;
  final OnectaController? onectaController;

  /// Journal des sondes du poêle et des clims.
  final ProbeStore? probeStore;

  /// Notifications, pour l'essai depuis le plan.
  final AlertNotifier? notifier;
  final HouseController? houseController;
  final HousePlanController? housePlan;

  /// Appareils et commandes pour la fiche d'une pièce ouverte par un lien ou la recherche.
  final List<PlanDeviceInfo> Function()? deviceInfos;
  final PlanCommands? commands;
  final Listenable? live;

  /// Accueil réglable : la fiche d'une pièce y épingle des favoris.
  final DashboardPrefsController? dashboardPrefs;
  final PlaceListController? placeList;
  final WeatherController? weatherController;

  /// Sauvegarde et restauration ; le bouton n'apparaît que si les fichiers et la relecture sont fournis.
  final BackupFiles? backupFiles;
  final AppearanceController? appearance;
  final NotesController? notes;
  final DryingController? drying;
  final SiteBudgetController? budget;

  /// Épingle un raccourci de pièce sur l'écran d'accueil d'Android.
  final Future<bool> Function(String pRoom)? pinRoom;

  /// Pièces demandées par un lien (raccourci d'écran d'accueil).
  final ValueNotifier<RoomRequest?>? roomLinks;

  /// Tri, filtre, regroupement et favoris de la liste ; sans lui, la liste reste groupée par étage.
  final ListPrefsController? listPrefs;

  /// Historique des commandes ; son écran n'apparaît que s'il est fourni.
  final CommandLog? commandLog;

  /// Nouveautés déjà montrées ; sans lui, la carte des nouveautés n'apparaît pas.
  final SeenNewsStore? seenNews;
  final Future<void> Function()? onRestored;

  /// Journal d'erreurs ; son bouton « À propos » n'apparaît que s'il est fourni.
  final ErrorLogStore? errorLog;

  /// Journal détaillé, activable dans « À propos ».
  final DetailLog? detailLog;

  /// Journal des réglages changés, montré dans « À propos ».
  final SettingsJournal? settingsJournal;

  /// Code d'accès et lecture seule, réglés dans « À propos ».
  final AccessControls? access;

  Future<void> _import(BuildContext pContext) async {
    final vText = await pickFile();
    if (vText == null || !pContext.mounted) {
      return;
    }
    final vCount = await controller.importText(vText);
    if (!pContext.mounted) {
      return;
    }
    final vTexts = AppLocalizations.of(pContext);
    final vMessage = vCount != null
        ? vTexts.importDone(vCount)
        : switch (controller.problem!) {
            ExchangeProblem.notJson => vTexts.importNotJson,
            ExchangeProblem.wrongVersion => vTexts.importWrongVersion,
            ExchangeProblem.noSensors => vTexts.importNoSensors,
          };
    ScaffoldMessenger.of(pContext).showSnackBar(SnackBar(content: Text(vMessage)));
  }

  /// Lit une mesure sur chaque capteur à portée et le dit.
  Future<void> _refresh(BuildContext pContext) async {
    final vTexts = AppLocalizations.of(pContext);
    final vMessenger = ScaffoldMessenger.of(pContext);
    final vXiaomi = xiaomiLink;
    final vResults = await Future.wait([
      controller.refreshFromBluetooth(
        link ?? BleTp357Link(),
        pDetail: detailLog,
        pExpected: controller.sensors.length,
      ),
      if (vXiaomi != null) controller.refreshFromXiaomi(vXiaomi),
    ]);
    final vCount = vResults.fold<int>(0, (pSum, pCount) => pSum + pCount);
    vMessenger.hideCurrentSnackBar();
    vMessenger.showSnackBar(SnackBar(content: Text(vTexts.refreshDone(vCount))));
  }

  /// Importe un export CSV de l'appli ThermoPro dans un capteur au choix ou dans un nouveau.
  Future<void> importCsv(BuildContext pContext) async {
    final vTexts = AppLocalizations.of(pContext);
    final vMessenger = ScaffoldMessenger.of(pContext);
    final vFiles = await pickCsv();
    if (vFiles.isEmpty || !pContext.mounted) {
      return;
    }
    if (vFiles.length > 1) {
      await _importMany(vFiles, vMessenger, vTexts);

      return;
    }
    final vFile = vFiles.single;
    final vCsv = parseThermoproCsv(vFile.text, vFile.name);
    if (vCsv == null || vCsv.readings.isEmpty) {
      vMessenger.showSnackBar(
        SnackBar(content: Text(vCsv == null ? vTexts.csvNotCsv : vTexts.csvEmpty)),
      );

      return;
    }
    final vTarget = await showDialog<String>(
      context: pContext,
      builder: (pDialog) => SimpleDialog(
        title: Text(vTexts.csvTitle),
        children: [
          SimpleDialogOption(
            onPressed: () => Navigator.pop(pDialog, vCsv.sensorName),
            child: Text(vTexts.csvNew(vCsv.sensorName)),
          ),
          for (final vSensor in controller.sensors)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(pDialog, vSensor.name),
              child: Text(vSensor.title),
            ),
        ],
      ),
    );
    if (vTarget == null) {
      return;
    }
    final vCount = await controller.importReadings(vTarget, vCsv.readings);
    vMessenger.showSnackBar(SnackBar(content: Text(vTexts.csvDone(vCount, vTarget, vCsv.skipped))));
  }

  /// Plusieurs exports d'un coup : chacun va dans le capteur de même nom (créé au besoin), d'après
  /// le nom du fichier. Les fichiers qui ne sont pas des exports sont comptés et ignorés.
  Future<void> _importMany(
    List<({String name, String text})> pFiles,
    ScaffoldMessengerState pMessenger,
    AppLocalizations pTexts,
  ) async {
    var vImported = 0;
    var vReadings = 0;
    var vIgnored = 0;
    for (final vFile in pFiles) {
      final vCsv = parseThermoproCsv(vFile.text, vFile.name);
      if (vCsv == null || vCsv.readings.isEmpty) {
        vIgnored++;
        continue;
      }
      vReadings += await controller.importReadings(vCsv.sensorName, vCsv.readings);
      vImported++;
    }
    pMessenger.showSnackBar(
      SnackBar(content: Text(pTexts.csvManyDone(vImported, vReadings, vIgnored))),
    );
  }

  void open(BuildContext pContext, WidgetBuilder pBuilder) =>
      Navigator.push<void>(pContext, MaterialPageRoute(builder: pBuilder));

  /// Ouvre la fiche d'un capteur, avec ce qu'elle sait de la maison.
  void _openSensor(BuildContext pContext, Sensor pSensor, List<Sensor> pSensors, House pHouse) =>
      Navigator.push<void>(
        pContext,
        MaterialPageRoute(
          builder: (_) => SensorDetailScreen(
            sensor: pSensor,
            onRename: (pLabel) => controller.rename(pSensor.name, pLabel),
            onSplit: (pFrom, pTo, pName) => controller.splitPeriod(pSensor.name, pFrom, pTo, pName),
            outdoor: weatherController?.readings ?? const [],
            clim: climInGaps(
              pSensor.readings,
              roomClimReadings(pHouse, controller.probes, pSensor.name),
            ),
            clock: clock,
            notes: notes,
            others: pSensors,
            house: pHouse,
            saveFile: saveFile,
            onEditPlace: houseController == null
                ? null
                : () async {
                    final vPlace = await editPlace(
                      pContext,
                      houseController!.house.placeOf(pSensor.name),
                    );
                    if (vPlace != null) {
                      await houseController!.setPlace(pSensor.name, vPlace);
                    }
                  },
          ),
        ),
      );

  /// Ouvre la recherche : les pièces, les capteurs (nom, nom donné, pièce) et les écrans du menu.
  void search(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vHouse = houseController?.house ?? const House();
    final vSensors = controller.sensors;
    final vNavigator = Navigator.of(pContext);
    final vScreens = [
      for (final vGroup in menuGroups(pContext, vTexts))
        for (final vEntry in vGroup.entries)
          if (vEntry.enabled)
            SearchItem(
              title: vEntry.label,
              icon: vEntry.icon,
              onTap: () {
                vNavigator.pop();
                vEntry.onTap();
              },
            ),
    ];
    final vItems = [
      for (final vSensor in vSensors)
        SearchItem(
          title: vSensor.title,
          subtitle: _placeSummary(vTexts, vHouse.placeOf(vSensor.name)),
          words: [vSensor.name, vHouse.placeOf(vSensor.name).room],
          onTap: () {
            vNavigator.pop();
            _openSensor(pContext, vSensor, vSensors, vHouse);
          },
        ),
    ];
    final vRoomNames = {
      for (final vSensor in vSensors)
        if (vHouse.placeOf(vSensor.name).room.isNotEmpty && !vHouse.placeOf(vSensor.name).outdoor)
          vHouse.placeOf(vSensor.name).room,
    }.toList()..sort();
    final vRooms = [
      for (final vName in vRoomNames)
        SearchItem(
          title: vName,
          icon: Icons.meeting_room_outlined,
          onTap: () {
            vNavigator.pop();
            openRoomLink(pContext, vName);
          },
        ),
    ];
    open(pContext, (_) => SearchScreen(sensors: vItems, screens: vScreens, rooms: vRooms));
  }

  /// Ouvre la fiche d'une pièce demandée par un lien ; une pièce inconnue ou une maison sans plan
  /// n'ouvre rien.
  void openRoomLink(BuildContext pContext, String pRoom) {
    final vHouse = houseController;
    if (vHouse == null ||
        roomSheet(pRoom, controller.sensors, vHouse.house, const [], DateTime.now()) == null) {
      return;
    }
    open(
      pContext,
      (_) => RoomSheetScreen(
        room: pRoom,
        sensors: controller,
        house: vHouse,
        notes: notes,
        drying: drying,
        budget: budget,
        pinRoom: pinRoom,
        files: files,
        saveFile: saveFile,
        plan: housePlan,
        deviceInfos: deviceInfos,
        commands: commands,
        live: live,
        favorites: dashboardPrefs,
        offPeak: acController?.runs.offPeak,
      ),
    );
  }

  @override
  Widget build(BuildContext pContext) =>
      RoomLinkListener(links: roomLinks, onOpen: openRoomLink, child: _scaffold(pContext));

  Widget _scaffold(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);

    return Scaffold(
      appBar: AppBar(
        title: Text(devicesTop == null ? vTexts.sensorsTitle : vTexts.devicesTitle),
        actions: [
          if (menuButton)
            IconButton(
              key: const Key('sensors-menu'),
              tooltip: vTexts.navMenu,
              icon: const Icon(Icons.apps),
              onPressed: () => open(pContext, (_) => menuHub(pContext, popOnTap: true)),
            ),
          IconButton(
            tooltip: vTexts.searchOpen,
            icon: const Icon(Icons.search),
            onPressed: () => search(pContext),
          ),
          IconButton(
            tooltip: vTexts.refreshOpen,
            icon: const Icon(Icons.refresh),
            onPressed: () => _refresh(pContext),
          ),
          IconButton(
            tooltip: vTexts.liveOpen,
            icon: const Icon(Icons.bluetooth_searching),
            onPressed: () => open(
              pContext,
              (_) => LiveScreen(
                link: link ?? BleTp357Link(),
                controller: controller,
                background: background,
                files: files,
                detail: detailLog,
              ),
            ),
          ),
          PopupMenuButton<String>(
            key: const Key('sensors-more'),
            tooltip: vTexts.sensorsMore,
            onSelected: (pEntry) {
              if (pEntry == 'list-options') {
                showModalBottomSheet<void>(
                  context: pContext,
                  builder: (_) => ListOptionsSheet(controller: listPrefs!),
                );
              } else {
                showHelp(pContext, HelpTopic.sensors);
              }
            },
            itemBuilder: (_) => [
              if (listPrefs != null)
                PopupMenuItem(
                  key: const Key('list-options'),
                  value: 'list-options',
                  child: Text(vTexts.listOptionsOpen),
                ),
              PopupMenuItem(
                key: const Key('help-sensors'),
                value: 'help',
                child: Text(vTexts.helpOpen),
              ),
            ],
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _import(pContext),
        icon: const Icon(Icons.file_open_outlined),
        label: Text(vTexts.importFile),
      ),
      // Onglet Appareils : des tuiles, comme Pièces et Menu ; la liste des capteurs est derrière la
      // tuile « Capteurs » (écran sans [devicesTop]).
      body: devicesTop != null
          ? ListView(padding: const EdgeInsets.only(bottom: 96), children: [devicesTop!])
          : ListenableBuilder(
              listenable: Listenable.merge([controller, ?houseController, ?listPrefs]),
              builder: (pContext, _) {
                final vSensors = controller.sensors;
                if (vSensors.isEmpty) {
                  final vEmpty = Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Text(vTexts.sensorsEmpty, textAlign: TextAlign.center),
                    ),
                  );

                  return devicesTop == null ? vEmpty : ListView(children: [devicesTop!, vEmpty]);
                }
                final vHouse = houseController?.house ?? const House();
                final vPrefs = listPrefs?.prefs ?? const ListPrefs();
                final vNow = DateTime.now();
                final vSections = listSections(vSensors, vHouse, vPrefs, vNow);
                final vFresh = vSensors.where((pS) => isFreshSensor(pS, vHouse, vNow)).length;
                final vTitled = vHouse.places.isNotEmpty;
                final vItems = <Widget>[
                  ?devicesTop,
                  if (vPrefs.indicators.isNotEmpty)
                    HomeIndicatorsStrip(
                      values: indicatorValues(
                        vPrefs.indicators,
                        vSensors,
                        vHouse,
                        vNow,
                        pForecast: weatherController?.forecast ?? const [],
                      ),
                    ),
                  if (listPrefs != null && vFresh > 0 && vPrefs.filter != ListFilter.fresh)
                    FreshSensorsCard(
                      count: vFresh,
                      onShow: () => listPrefs!.setFilter(ListFilter.fresh),
                    ),
                  if (vSections.isEmpty)
                    Column(
                      key: const Key('list-empty-filter'),
                      children: [
                        Text(vTexts.listFilterEmpty, textAlign: TextAlign.center),
                        TextButton(
                          key: const Key('list-clear-filter'),
                          onPressed: () => listPrefs?.setFilter(ListFilter.all),
                          child: ActionLabel(Icons.delete_outline, vTexts.listFilterClear),
                        ),
                      ],
                    ),
                  for (final vSection in vSections) ...[
                    if (!vSection.flat && (vTitled || vSection.favorites))
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          _sectionTitle(vTexts, vSection),
                          style: Theme.of(pContext).textTheme.titleSmall,
                        ),
                      ),
                    AdaptiveCards(
                      children: [
                        for (final vSensor in vSection.sensors)
                          SensorCard(
                            sensor: vSensor,
                            now: clock(),
                            badge: files == null
                                ? null
                                : Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      SensorLinkLight(
                                        files: files!,
                                        name: vSensor.name,
                                        clock: clock,
                                      ),
                                      const SizedBox(width: 6),
                                      SensorBatteryIcon(files: files!, name: vSensor.name),
                                    ],
                                  ),
                            place: _roomOnly(vHouse.placeOf(vSensor.name), vSensor.name),
                            favorite: vPrefs.favorites.contains(vSensor.name),
                            onFavorite: listPrefs == null
                                ? null
                                : () => listPrefs!.toggleFavorite(vSensor.name),
                            onTap: () => _openSensor(pContext, vSensor, vSensors, vHouse),
                          ),
                      ],
                    ),
                  ],
                ];

                final vList = RefreshIndicator(
                  onRefresh: () => _refresh(pContext),
                  child: ListView.separated(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                    itemCount: vItems.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (_, pIndex) => vItems[pIndex],
                  ),
                );
                if (seenNews == null) {
                  return vList;
                }

                return Column(
                  children: [
                    WhatsNewCard(store: seenNews!),
                    Expanded(child: vList),
                  ],
                );
              },
            ),
    );
  }
}

String _sectionTitle(AppLocalizations pTexts, ListSection pSection) {
  if (pSection.favorites) {
    return pTexts.groupFavorites;
  }
  if (pSection.outdoor) {
    return pTexts.groupOutdoor;
  }

  return pSection.floor == null ? pTexts.groupUnplaced : floorName(pTexts, pSection.floor!);
}

/// Pièce seule : l'étage figure déjà dans l'en-tête de la section.
String? _roomOnly(SensorPlace pPlace, String pTitle) {
  final vRoom = pPlace.room.trim();

  return vRoom.isEmpty || vRoom == pTitle ? null : vRoom;
}

/// « Chambre · Premier étage », ou rien quand l'emplacement est vide.
String? _placeSummary(AppLocalizations pTexts, SensorPlace pPlace) {
  if (pPlace.isEmpty) {
    return null;
  }
  final vRoom = pPlace.room.trim();
  final vFloor = pPlace.outdoor
      ? pTexts.groupOutdoor
      : pPlace.floor == null
      ? ''
      : floorName(pTexts, pPlace.floor!);
  if (vRoom.isEmpty || vFloor.isEmpty) {
    return vRoom.isEmpty ? vFloor : vRoom;
  }

  return pTexts.placeSummary(vRoom, vFloor);
}
