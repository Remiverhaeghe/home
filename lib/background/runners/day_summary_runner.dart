import 'dart:io';

import '../../logic/clim_fallback.dart';
import '../../logic/day_summary.dart';
import '../../logic/pending_readings.dart';
import '../../logic/rooms.dart';
import '../../storage/background_files.dart';
import '../../storage/file_sensor_store.dart';
import '../../storage/house_store.dart';
import '../../storage/probe_store.dart';
import '../notify/alert_notifier.dart';
import '../background_units.dart';

/// Envoie le résumé du matin quand il est voulu, que l'heure est passée et qu'il n'est pas encore
/// parti aujourd'hui. Les capteurs sont ceux du fichier de l'appli plus les relevés en attente.
/// Renvoie true quand un résumé est parti.
Future<bool> sendDaySummaryIfDue({
  required Directory pFolder,
  required DateTime pNow,
  required AlertNotifier pNotifier,
}) async {
  final vFiles = BackgroundFiles(pFolder);
  if (!await vFiles.summaryEnabled() ||
      !summaryDue(
        pNow,
        pLastSent: await vFiles.lastSummary(),
        pHour: await vFiles.summaryStartHour(),
      )) {
    return false;
  }
  final vHouse = await FileHouseStore(File('${pFolder.path}/maison.json')).load();
  final vSensors = withClimFallback(
    pSensors: applyPending(
      await FileSensorStore(File('${pFolder.path}/capteurs.json')).load(),
      await vFiles.peekPending(),
    ),
    pProbes: await FileProbeStore(File('${pFolder.path}/sondes.json')).load(),
    pProbeNames: const {},
    pHouse: vHouse,
    pNow: pNow,
  ).sensors;
  final vSummary = buildDaySummary(
    roomStatuses(vSensors, vHouse),
    pUnits: await backgroundUnits(pFolder),
  );
  if (vSummary == null) {
    return false;
  }
  await pNotifier.showSummary(vSummary.title, vSummary.body);
  await vFiles.markSummarySent(pNow);

  return true;
}
