import 'dart:io';

import '../../logic/backup_health.dart';
import '../../logic/day_summary.dart';
import '../../logic/notice_texts.dart';
import '../../logic/pending_readings.dart';
import '../../logic/reports.dart';
import '../../logic/signal_notes.dart';
import '../../logic/tomorrow_advice.dart';
import '../../logic/weather.dart';
import '../../storage/background_files.dart';
import '../../storage/file_sensor_store.dart';
import '../../storage/house_store.dart';
import '../../storage/weather_store.dart';
import '../../logic/units.dart';
import '../notify/alert_notifier.dart';
import '../background_units.dart';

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
      weeklyDue(pNow, pLastSent: await vFiles.lastWeekly(), pHour: await vFiles.summaryStartHour());
  if (!vEvening && !vWeekly) {
    return 0;
  }
  final vSensors = applyPending(
    await FileSensorStore(File('${pFolder.path}/capteurs.json')).load(),
    await vFiles.peekPending(),
  );
  final vHouse = await FileHouseStore(File('${pFolder.path}/maison.json')).load();
  final vUnits = await backgroundUnits(pFolder);
  var vSent = 0;
  if (vEvening) {
    final vSummary = buildEveningSummary(vSensors, vHouse, pNow, pUnits: vUnits);
    if (vSummary != null) {
      final vAdvice = await _tomorrowAdvice(pFolder, pNow, vUnits);
      final vNotice = NoticeTexts.of(vUnits.locale);
      final vReminder = backupReminder(await _lastBackup(pFolder), pNow, pTexts: vNotice);
      final vBody = vAdvice.isEmpty
          ? vSummary.body
          : '${vSummary.body} ${vNotice.tomorrow(vAdvice.join(' ; '))}';
      await pNotifier.showSummary(
        vSummary.title,
        vReminder == null ? vBody : '$vBody $vReminder',
        pId: eveningNotificationId,
      );
      await vFiles.markEveningSent(pNow);
      vSent++;
    }
  }
  if (vWeekly) {
    final vSignals = await vFiles.loadSignals();
    final vSummary = buildWeeklySummary(
      vSensors,
      vHouse,
      pNow,
      pUnits: vUnits,
      pBorderline: [
        for (final vEntry in vSignals.entries)
          if (signalNeedsRelay(vEntry.value, pNow)) vEntry.key,
      ],
    );
    if (vSummary != null) {
      await pNotifier.showSummary(vSummary.title, vSummary.body, pId: weeklyNotificationId);
      await vFiles.markWeeklySent(pNow);
      vSent++;
    }
  }

  return vSent;
}

/// Date de la dernière sauvegarde notée par l'appli, null sans fichier lisible.
Future<DateTime?> _lastBackup(Directory pFolder) async {
  final vFile = File('${pFolder.path}/derniere-sauvegarde.txt');

  return await vFile.exists() ? DateTime.tryParse((await vFile.readAsString()).trim()) : null;
}

/// Conseils de demain d'après les prévisions rangées par l'appli ; vide sans fichier récent.
Future<List<String>> _tomorrowAdvice(Directory pFolder, DateTime pNow, Units pUnits) async {
  final vForecastFile = File('${pFolder.path}/previsions.json');
  if (!await vForecastFile.exists()) {
    return const [];
  }
  final vArchive = await FileWeatherStore(File('${pFolder.path}/meteo.json')).load();

  return tomorrowAdvice(
    pForecast: parseForecastFile(await vForecastFile.readAsString(), pNow),
    pArchive: vArchive.readings,
    pNow: pNow,
    pUnits: pUnits,
  );
}
