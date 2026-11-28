import 'dart:io';

import '../logic/day_summary.dart';
import '../logic/pending_readings.dart';
import '../logic/reports.dart';
import '../storage/background_files.dart';
import '../storage/file_sensor_store.dart';
import '../storage/house_store.dart';
import 'alert_notifier.dart';

/// Envoie le bilan du soir et celui du lundi quand ils sont voulus et que leur heure est passée.
/// Les capteurs sont ceux du fichier de l'appli plus les relevés en attente. Renvoie le nombre de
/// notifications parties.
Future<int> sendReportsIfDue({
  required Directory pFolder,
  required DateTime pNow,
  required AlertNotifier pNotifier,
}) async {
  final vFiles = BackgroundFiles(pFolder);
  final vEvening =
      await vFiles.eveningEnabled() &&
      summaryDue(
        pNow,
        pLastSent: await vFiles.lastEvening(),
        pHour: await vFiles.eveningStartHour(),
      );
  final vWeekly =
      await vFiles.weeklyEnabled() &&
      weeklyDue(
        pNow,
        pLastSent: await vFiles.lastWeekly(),
        pHour: await vFiles.summaryStartHour(),
      );
  if (!vEvening && !vWeekly) {
    return 0;
  }
  final vSensors = applyPending(
    await FileSensorStore(File('${pFolder.path}/capteurs.json')).load(),
    await vFiles.peekPending(),
  );
  final vHouse = await FileHouseStore(File('${pFolder.path}/maison.json')).load();
  var vSent = 0;
  if (vEvening) {
    final vSummary = buildEveningSummary(vSensors, vHouse, pNow);
    if (vSummary != null) {
      await pNotifier.showSummary(vSummary.title, vSummary.body, pId: eveningNotificationId);
      await vFiles.markEveningSent(pNow);
      vSent++;
    }
  }
  if (vWeekly) {
    final vSummary = buildWeeklySummary(vSensors, vHouse, pNow);
    if (vSummary != null) {
      await pNotifier.showSummary(vSummary.title, vSummary.body, pId: weeklyNotificationId);
      await vFiles.markWeeklySent(pNow);
      vSent++;
    }
  }

  return vSent;
}
