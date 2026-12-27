import 'dart:async';
import 'dart:io';
import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/material.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:path_provider/path_provider.dart';

import 'app.dart';
import 'ble/xiaomi_link.dart';
import 'background/notify/alert_notifier.dart';
import 'background/background_control.dart';
import 'background/service_watch.dart';
import 'l10n/gen/app_localizations.dart';
import 'logic/error_log.dart';
import 'logic/fire_and_log.dart';
import 'native/room_pinner.dart';
import 'net/daikin_link.dart';
import 'logic/ac_units.dart';
import 'logic/probes.dart';
import 'net/onecta_link.dart';
import 'net/pellet_link.dart';
import 'net/weather_link.dart';
import 'net/relay_link.dart';
import 'state/ac_controller.dart';
import 'state/app_resume_tasks.dart';
import 'state/plan_controller.dart';
import 'state/house_controller.dart';
import 'state/house_plan_controller.dart';
import 'state/place_list_controller.dart';
import 'state/appearance_controller.dart';
import 'state/command_log.dart';
import 'state/dashboard_prefs_controller.dart';
import 'state/window_rules_controller.dart';
import 'state/list_prefs_controller.dart';
import 'state/drying_controller.dart';
import 'state/site_budget_controller.dart';
import 'native/photo_capture.dart';
import 'native/quote_picker.dart';
import 'state/notes_controller.dart';
import 'state/onecta_controller.dart';
import 'state/probe_recorder.dart';
import 'state/pellet_controller.dart';
import 'state/weather_controller.dart';
import 'state/relay_controller.dart';
import 'state/room_icons_controller.dart';
import 'state/sensors_controller.dart';
import 'storage/ac_runs_store.dart';
import 'storage/detail_log.dart';
import 'storage/clim_timer_store.dart';
import 'storage/scene_runs_store.dart';
import 'storage/settings_journal.dart';
import 'storage/lock_store.dart';
import 'state/access_controls.dart';
import 'storage/error_log_store.dart';
import 'storage/ac_store.dart';
import 'storage/appearance_store.dart';
import 'storage/backup_files.dart';
import 'storage/background_files.dart';
import 'storage/native_inbox.dart';
import 'storage/file_sensor_store.dart';
import 'storage/house_plan_store.dart';
import 'storage/place_list_store.dart';
import 'storage/house_store.dart';
import 'storage/label_store.dart';
import 'storage/goal_store.dart';
import 'storage/pause_store.dart';
import 'storage/plan_store.dart';
import 'storage/command_store.dart';
import 'storage/dashboard_prefs_store.dart';
import 'storage/window_rules_store.dart';
import 'storage/list_prefs_store.dart';
import 'storage/drying_store.dart';
import 'storage/course_list_store.dart';
import 'storage/site_budget_store.dart';
import 'ui/sensors_screen.dart' show saveFileDialog;
import 'storage/note_photos.dart';
import 'storage/quote_files.dart';
import 'storage/notes_store.dart';
import 'storage/seen_news_store.dart';
import 'storage/pellet_runs_store.dart';
import 'storage/onecta_store.dart';
import 'storage/pellet_store.dart';
import 'storage/probe_store.dart';
import 'storage/response_log.dart';
import 'storage/weather_store.dart';
import 'storage/relay_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  FlutterForegroundTask.initCommunicationPort();
  final vFolder = await getApplicationDocumentsDirectory();
  final vErrors = FileErrorLogStore(File('${vFolder.path}/journal-erreurs.txt'));
  // Les erreurs vont dans un journal local, jamais sur Internet
  final vPreviousHandler = FlutterError.onError;
  FlutterError.onError = (pDetails) {
    unawaited(vErrors.append(errorEntry(DateTime.now(), pDetails.exception, pDetails.stack)));
    vPreviousHandler?.call(pDetails);
  };
  onFireFailure = (pContext, pError, pStack) =>
      unawaited(vErrors.append(errorEntry(DateTime.now(), '$pContext : $pError', pStack)));
  PlatformDispatcher.instance.onError = (pError, pStack) {
    unawaited(vErrors.append(errorEntry(DateTime.now(), pError, pStack)));

    return true;
  };
  final vController = SensorsController(
    FileSensorStore(File('${vFolder.path}/capteurs.json')),
    FileLabelStore(File('${vFolder.path}/noms-capteurs.json')),
  );
  await vController.load();
  final vRoomIcons = RoomIconsController(
    FileLabelStore(File('${vFolder.path}/icones-pieces.json')),
  );
  await vRoomIcons.load();
  final vDetail = FileDetailLog(vFolder);
  await vDetail.enableOnce();
  final vResponses = FileResponseLog(vFolder);
  final vReadOnly = ReadOnlyController(FileReadOnlyStore(vFolder));
  await vReadOnly.load();
  final vCommands = CommandLog(FileCommandStore(File('${vFolder.path}/commandes.json')));
  await vCommands.load();
  final vAc = AcController(
    FileAcStore(File('${vFolder.path}/climatisations.json')),
    HttpDaikinLink(detail: vDetail, responses: vResponses),
    runsStore: FileAcRunsStore(File('${vFolder.path}/marche-clims.json')),
    detail: vDetail,
    readOnly: vReadOnly,
    commands: vCommands,
  );
  await vAc.load();
  final vSettingsJournal = FileSettingsJournal(vFolder);
  final vLock = AppLockController(FileLockStore(vFolder));
  await vLock.load();
  final vPlan = PlanController(
    FilePlanStore(vFolder),
    vAc,
    vController,
    journal: vSettingsJournal,
    goalStore: FileGoalStore(vFolder),
    pauseStore: FilePauseStore(vFolder),
  );
  await vPlan.load();
  final vRelays = RelayController(
    FileRelayStore(File('${vFolder.path}/relais.json')),
    HttpRelayLink(detail: vDetail, responses: vResponses),
    detail: vDetail,
    readOnly: vReadOnly,
    commands: vCommands,
    stateStore: FileRelayStateStore(File('${vFolder.path}/relais-etat.json')),
  );
  await vRelays.load();
  final vPellet = PelletController(
    FilePelletStore(File('${vFolder.path}/poele.json')),
    HttpsPelletLink(detail: vDetail, responses: vResponses),
    runsStore: FilePelletRunsStore(File('${vFolder.path}/marche-poele.json')),
    detail: vDetail,
    readOnly: vReadOnly,
    commands: vCommands,
  );
  await vPellet.load();
  final vOnecta = OnectaController(
    FileOnectaStore(File('${vFolder.path}/onecta.json')),
    HttpOnectaLink(detail: vDetail),
    detail: vDetail,
    commands: vCommands,
    readOnly: vReadOnly,
    onRead: (pClims, pAt) async {
      await recordOnectaProbes(
        pStore: FileProbeStore(File('${vFolder.path}/sondes.json')),
        pClims: pClims,
        pNow: pAt,
      );
    },
    onState: (pClims, pAt) => vAc.recordCloud([
      for (final vClim in pClims)
        if (vClim.online) (AcUnit(name: vClim.name, host: onectaProbeId(vClim.key)), vClim.on),
    ], pAt),
  );
  await vOnecta.load();
  await vController.attachProbes(
    FileProbeStore(File('${vFolder.path}/sondes.json')),
    () => probeNamesOf(pAc: vAc, pOnecta: vOnecta, pPellet: vPellet),
  );
  final vHouse = HouseController(FileHouseStore(File('${vFolder.path}/maison.json')));
  await vHouse.load();
  final vPlan2 = HousePlanController(FileHousePlanStore(File('${vFolder.path}/plan-maison.json')));
  await vPlan2.load(seed: vHouse.house);
  final vPlaces = PlaceListController(FilePlaceListStore(File('${vFolder.path}/lieux.json')));
  await vPlaces.load();
  final vWeather = WeatherController(
    FileWeatherStore(File('${vFolder.path}/meteo.json')),
    HttpWeatherLink(),
  );
  await vWeather.load();
  final vLook = AppearanceController(FileAppearanceStore(File('${vFolder.path}/apparence.json')));
  await vLook.load();
  final vNotes = NotesController(
    FileNotesStore(File('${vFolder.path}/notes.json')),
    photos: FileNotePhotos(Directory('${vFolder.path}/photos'), capturePhoto),
  );
  await vNotes.load();
  final vDrying = DryingController(FileDryingStore(File('${vFolder.path}/sechage.json')));
  await vDrying.load();
  final vBudget = SiteBudgetController(
    FileSiteBudgetStore(File('${vFolder.path}/budget-chantier.json')),
    quotes: FileQuoteFiles(Directory('${vFolder.path}/devis'), pickQuote, saveFileDialog),
    courseStore: FileCourseListStore(File('${vFolder.path}/courses-chantier.json')),
  );
  await vBudget.load();
  final vList = ListPrefsController(FileListPrefsStore(File('${vFolder.path}/liste.json')));
  await vList.load();
  final vDashboard = DashboardPrefsController(
    FileDashboardPrefsStore(File('${vFolder.path}/accueil.json')),
  );
  await vDashboard.load();
  final vWindowRules = WindowRulesController(
    FileWindowRulesStore(File('${vFolder.path}/fenetres.json')),
  );
  await vWindowRules.load();
  // Sans autorisation ou sans lieu, rien ne part ; au plus une récupération par heure
  unawaited(vWeather.refresh(vHouse.house.location));
  final vFiles = BackgroundFiles(vFolder);
  final vBackground = ForegroundBackgroundControl();
  final vFrench = lookupAppLocalizations(const Locale('fr'));
  unawaited(
    ensureReadingService(
      pFiles: vFiles,
      pControl: vBackground,
      pDetail: vDetail,
      pTitle: vFrench.backgroundNotificationTitle,
      pText: vFrench.backgroundNotificationText,
    ),
  );
  final vNotifier = LocalAlertNotifier();
  await vNotifier.requestPermission();
  runApp(
    HomeApp(
      controller: vController,
      xiaomiLink: BleXiaomiLink(),
      acController: vAc,
      planController: vPlan,
      relayController: vRelays,
      pelletController: vPellet,
      onectaController: vOnecta,
      probeStore: FileProbeStore(File('${vFolder.path}/sondes.json')),
      errorLog: vErrors,
      detailLog: vDetail,
      settingsJournal: vSettingsJournal,
      access: AccessControls(lock: vLock, readOnly: vReadOnly),
      houseController: vHouse,
      housePlan: vPlan2,
      placeList: vPlaces,
      roomIcons: vRoomIcons,
      weatherController: vWeather,
      backupFiles: BackupFiles(vFolder),
      appearance: vLook,
      notes: vNotes,
      drying: vDrying,
      budget: vBudget,
      pinRoom: pinRoomShortcut,
      listPrefs: vList,
      dashboardPrefs: vDashboard,
      windowRules: vWindowRules,
      commandLog: vCommands,
      seenNews: FileSeenNewsStore(File('${vFolder.path}/nouveautes-vues.json')),
      onRestored: () async {
        await vController.load();
        await vAc.load();
        await vPlan.load();
        await vRelays.load();
        await vPellet.load();
        await vHouse.load();
        await vWeather.load();
        await vLook.load();
        await vNotes.load();
        await vDrying.load();
        await vBudget.load();
        await vList.load();
        await vCommands.load();
      },
      notifier: vNotifier,
      background: vBackground,
      files: vFiles,
      nativeInbox: NativeInbox(vFolder),
      sceneRuns: FileSceneRunsStore(File('${vFolder.path}/scenes-heure.json')),
      climTimers: FileClimTimerStore(File('${vFolder.path}/programmations.json')),
      climTimerRuns: FileSceneRunsStore(File('${vFolder.path}/programmations-faites.json')),
      firstRun: !await vFiles.firstRunDone() && vController.sensors.isEmpty,
    ),
  );
}
