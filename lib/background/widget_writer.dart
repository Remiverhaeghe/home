import 'dart:io';

import '../logic/alerts.dart';
import '../logic/home_widget.dart';
import '../logic/house.dart';
import '../logic/pending_readings.dart';
import '../logic/plan_widget.dart';
import '../logic/room_curve.dart';
import '../logic/rooms.dart';
import '../logic/sensor_drift.dart';
import '../storage/background_files.dart';
import '../storage/file_sensor_store.dart';
import '../storage/house_plan_store.dart';
import '../storage/house_store.dart';
import '../storage/window_rules_store.dart';

/// Écrit `widget.json`, que le widget d'écran d'accueil lit. Les capteurs sont ceux du fichier de
/// l'appli plus les relevés en attente, comme pour le résumé du matin. Renvoie false quand aucune
/// pièce n'a de relevé : le fichier n'est alors pas touché.
Future<bool> writeHomeWidget({required Directory pFolder, required DateTime pNow}) async {
  final vSensors = applyPending(
    await FileSensorStore(File('${pFolder.path}/capteurs.json')).load(),
    await BackgroundFiles(pFolder).peekPending(),
  );
  final vHouse = await FileHouseStore(File('${pFolder.path}/maison.json')).load();
  final vRooms = roomStatuses(vSensors, vHouse);
  if (vRooms.isEmpty) {
    return false;
  }
  final vFiles = BackgroundFiles(pFolder);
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
        for (final vAlert in vAlerts) alertSummary([vAlert]),
      ],
      {for (final vRoom in vRooms) vRoom.room.toLowerCase(): roomCurve(vSensors, vRoom, pNow)},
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
