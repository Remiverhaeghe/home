import 'dart:io';

import '../logic/alerts.dart';
import '../logic/clim_fallback.dart';
import '../logic/energy_widget.dart';
import '../logic/home_widget.dart';
import '../logic/house.dart';
import '../logic/pending_readings.dart';
import '../logic/plan_widget.dart';
import '../logic/room_curve.dart';
import '../logic/room_decisions.dart';
import '../logic/rooms.dart';
import '../logic/onecta_plan.dart';
import '../logic/sensor_drift.dart';
import '../logic/timers_widget.dart';
import '../logic/week_energy.dart';
import '../storage/ac_runs_store.dart';
import '../storage/ac_store.dart';
import '../storage/background_files.dart';
import '../storage/clim_timer_store.dart';
import '../storage/command_store.dart';
import '../storage/file_sensor_store.dart';
import '../storage/house_plan_store.dart';
import '../storage/house_store.dart';
import '../storage/onecta_store.dart';
import '../storage/probe_store.dart';
import '../storage/pellet_runs_store.dart';
import '../storage/window_rules_store.dart';
import 'background_units.dart';

/// Écrit `widget.json`, que le widget d'écran d'accueil lit. Les capteurs sont ceux du fichier de
/// l'appli plus les relevés en attente, comme pour le résumé du matin. Renvoie false quand aucune
/// pièce n'a de relevé : le fichier n'est alors pas touché.
Future<bool> writeHomeWidget({required Directory pFolder, required DateTime pNow}) async {
  await _writeTimersWidget(pFolder, pNow);
  await _writeEnergyWidget(pFolder, pNow);
  final vHouse = await FileHouseStore(File('${pFolder.path}/maison.json')).load();
  final vSensors = withClimFallback(
    pSensors: applyPending(
      await FileSensorStore(File('${pFolder.path}/capteurs.json')).load(),
      await BackgroundFiles(pFolder).peekPending(),
    ),
    pProbes: await FileProbeStore(File('${pFolder.path}/sondes.json')).load(),
    pProbeNames: const {},
    pHouse: vHouse,
    pNow: pNow,
  ).sensors;
  final vRooms = roomStatuses(vSensors, vHouse);
  if (vRooms.isEmpty) {
    return false;
  }
  final vFiles = BackgroundFiles(pFolder);
  final vUnits = await backgroundUnits(pFolder);
  final vAlerts = evaluateAlerts(
    vSensors,
    pNow,
    pWatched: {for (final vDevice in await vFiles.loadFollowed()) vDevice.name},
    pOutdoor: {
      for (final vEntry in vHouse.places.entries)
        if (vEntry.value.outdoor) vEntry.key,
    },
    pLimits: sensorLimits(vHouse),
    pRooms: sensorRooms(vHouse),
    pWindow: await FileWindowRulesStore(File('${pFolder.path}/fenetres.json')).load(),
  );
  await File('${pFolder.path}/widget.json').writeAsString(
    widgetJson(
      vRooms,
      pNow,
      await vFiles.widgetRooms(),
      [
        for (final vAlert in vAlerts) alertSummary([vAlert], pUnits: vUnits),
      ],
      {for (final vRoom in vRooms) vRoom.room.toLowerCase(): roomCurve(vSensors, vRoom, pNow)},
      roomDecisions(
        vRooms,
        await FileAcStore(File('${pFolder.path}/climatisations.json')).load(),
        await FileCommandStore(File('${pFolder.path}/commandes.json')).load(),
      ),
    ),
    flush: true,
  );
  await _writePlanWidget(pFolder, vRooms, pNow);

  return true;
}

/// Écrit `plan-widget.json` pour le widget du plan ; sans plan ou sans pièce relevée, le fichier
/// est retiré pour que le widget le dise au lieu d'afficher un vieux dessin.
Future<void> _writePlanWidget(Directory pFolder, List<RoomStatus> pRooms, DateTime pNow) async {
  final vFile = File('${pFolder.path}/plan-widget.json');
  final vPlan = await FileHousePlanStore(File('${pFolder.path}/plan-maison.json')).load();
  final vJson = vPlan == null ? null : planWidgetJson(vPlan, pRooms, pNow);
  if (vJson == null) {
    if (await vFile.exists()) {
      await vFile.delete();
    }

    return;
  }
  await vFile.writeAsString(vJson, flush: true);
}

/// Écrit `energie-widget.json` pour le widget de l'énergie de la semaine ; sans énergie connue, le
/// fichier est retiré pour que le widget le dise.
Future<void> _writeEnergyWidget(Directory pFolder, DateTime pNow) async {
  final vFile = File('${pFolder.path}/energie-widget.json');
  final vRuns = await FileAcRunsStore(File('${pFolder.path}/marche-clims.json')).load();
  final vPellet = await FilePelletRunsStore(File('${pFolder.path}/marche-poele.json')).load();
  final vJson = energyWidgetJson(
    weekEnergyOf(pRuns: vRuns, pHosts: vRuns.logs.keys.toList(), pPellet: vPellet, pNow: pNow),
  );
  if (vJson == null) {
    if (await vFile.exists()) {
      await vFile.delete();
    }

    return;
  }
  await vFile.writeAsString(vJson, flush: true);
}

/// Écrit `programmations-widget.json` pour le widget des programmations ; sans programmation à
/// venir, le fichier est retiré pour que le widget le dise.
Future<void> _writeTimersWidget(Directory pFolder, DateTime pNow) async {
  final vFile = File('${pFolder.path}/programmations-widget.json');
  final vTimers = await FileClimTimerStore(File('${pFolder.path}/programmations.json')).load();
  final vNames = {
    for (final vUnit in await FileAcStore(File('${pFolder.path}/climatisations.json')).load())
      vUnit.host: vUnit.name,
    for (final vClim in (await FileOnectaStore(File('${pFolder.path}/onecta.json')).load()).clims)
      onectaHostOf(vClim): vClim.name,
  };
  final vJson = timersWidgetJson(
    pTimers: vTimers,
    pNames: vNames,
    pNow: pNow,
    pUnits: await backgroundUnits(pFolder),
  );
  if (vJson == null) {
    if (await vFile.exists()) {
      await vFile.delete();
    }

    return;
  }
  await vFile.writeAsString(vJson, flush: true);
}
