/// Récupération planifiée de l'historique : une fois par soir, à partir de l'heure choisie, le
/// service relit l'historique de chaque TP357S suivi et le dépose dans un fichier que l'appli range
/// à son prochain lancement. Appelé à chaque tour du relevé ; ne fait rien le reste du temps.
library;

import '../../ble/tp357_link.dart';
import '../../logic/history_schedule.dart';
import '../background_units.dart';
import '../../logic/pending_readings.dart';
import '../../logic/tp357s.dart';
import '../../logic/tp357s_history.dart';
import '../../storage/background_files.dart';

/// Durée maximale de la lecture de l'historique d'un capteur.
const historyPerSensorLimit = Duration(minutes: 3);

/// Récupère l'historique si c'est dû. Rend le nombre de relevés déposés, 0 si rien n'était à faire.
///
/// Le jour est marqué fait quand tous les capteurs ont répondu. Sinon l'essai est compté et le tour
/// suivant réessaie, [historyMaxTries] fois au plus par jour.
Future<int> fetchHistoryIfDue({
  required BackgroundFiles pFiles,
  required Tp357Link pLink,
  required List<FollowedDevice> pDevices,
  required DateTime pNow,
  void Function(String pLine)? pNote,
  Future<void> Function(String pTitle, String pBody)? pNotice,
}) async {
  if (!await pFiles.historyEnabled()) {
    return 0;
  }
  final vTries = await pFiles.historyTriesToday(pNow);
  final vLastDone = await pFiles.lastHistoryDone();
  if (!historyFetchDue(
    pNow,
    pHour: await pFiles.historyStartHour(),
    pLastDone: vLastDone,
    pTriesToday: vTries,
  )) {
    return 0;
  }
  final vSensors = [
    for (final vDevice in pDevices)
      if (isTp357sName(vDevice.name)) vDevice,
  ];
  if (vSensors.isEmpty) {
    return 0;
  }
  final vWindows = historyWindows(pNow, vLastDone);
  await pFiles.noteHistoryTry(pNow, vTries + 1);
  final vAlready = await pFiles.historyDoneSensors(pNow);
  var rCount = 0;
  final vMissing = <String>[];
  for (final vDevice in vSensors) {
    if (vAlready.contains(vDevice.name)) {
      continue;
    }
    final vLines = <String>[];
    var vCompleted = false;
    try {
      await for (final vLine
          in pLink.probeHistory(vDevice.id, pNow, vWindows).timeout(historyPerSensorLimit)) {
        vLines.add(vLine);
        if (vLine.startsWith('relevé terminé')) {
          vCompleted = true;
          break;
        }
        if (vLine.startsWith('relevé interrompu')) {
          break;
        }
      }
    } on Object catch (pError) {
      pNote?.call('historique de ${vDevice.name} en échec : ${pError.runtimeType}');
    }
    if (!vCompleted) {
      vMissing.add(vDevice.name);
      pNote?.call('historique de ${vDevice.name} incomplet');
      continue;
    }
    final vReadings = readingsFromProbe(vLines, vWindows, pNow);
    await pFiles.appendHistory([
      for (final vReading in vReadings) pendingLine(vDevice.name, vReading),
    ]);
    await pFiles.noteHistorySensorDone(pNow, vDevice.name);
    rCount += vReadings.length;
  }
  if (vMissing.isEmpty) {
    await pFiles.markHistoryDone(pNow);
  }
  pNote?.call(
    'historique planifié : $rCount relevé(s), ${vMissing.isEmpty ? 'complet' : 'incomplet'}',
  );
  final vNotice = historyNotice(
    pCount: rCount,
    pMissing: vMissing,
    pTries: vTries + 1,
    pLanguage: (await backgroundUnits(pFiles.folder)).locale,
  );
  if (vNotice != null && (rCount > 0 || vMissing.isNotEmpty)) {
    await pNotice?.call(vNotice.title, vNotice.body);
  }

  return rCount;
}

/// Rattrapage après une absence : dès que les capteurs répondent de nouveau après [pOutage] (une
/// heure ou plus), relit la mémoire de chaque TP357S suivi sur la fenêtre qui couvre l'absence et
/// dépose les relevés comme la récupération du soir. Ne dépend pas du réglage du soir. Chaque étape
/// est notée dans le journal détaillé (rubrique « historique ») et le début et le bilan dans le
/// journal des erreurs, via [pLog]. Rend le nombre de relevés déposés.
Future<int> catchUpHistory({
  required BackgroundFiles pFiles,
  required Tp357Link pLink,
  required List<FollowedDevice> pDevices,
  required DateTime pNow,
  required Duration pOutage,
  required String pOutageText,
  required String pStamp,
  void Function(String pLine)? pNote,
  Future<void> Function(String pLine)? pLog,
}) async {
  if (!catchUpDue(pOutage)) {
    return 0;
  }
  final vSensors = [
    for (final vDevice in pDevices)
      if (isTp357sName(vDevice.name)) vDevice,
  ];
  if (vSensors.isEmpty) {
    pNote?.call('rattrapage non fait : aucun TP357S suivi');

    return 0;
  }
  final vWindows = catchUpWindows(pOutage);
  await pLog?.call(catchUpStartEntry(pStamp, pOutageText, vWindows));
  pNote?.call(
    'rattrapage après $pOutageText d\'absence : ${vSensors.length} capteur(s), '
    'fenêtres ${vWindows.join(', ')} min',
  );
  var rCount = 0;
  final vMissing = <String>[];
  for (final vDevice in vSensors) {
    final vLines = <String>[];
    var vCompleted = false;
    try {
      await for (final vLine
          in pLink.probeHistory(vDevice.id, pNow, vWindows).timeout(historyPerSensorLimit)) {
        vLines.add(vLine);
        if (vLine.startsWith('relevé terminé')) {
          vCompleted = true;
          break;
        }
        if (vLine.startsWith('relevé interrompu')) {
          break;
        }
      }
    } on Object catch (pError) {
      pNote?.call('rattrapage de ${vDevice.name} en échec : ${pError.runtimeType}');
    }
    if (!vCompleted) {
      vMissing.add(vDevice.name);
      pNote?.call('rattrapage de ${vDevice.name} incomplet');
      continue;
    }
    final vReadings = readingsFromProbe(vLines, vWindows, pNow);
    await pFiles.appendHistory([
      for (final vReading in vReadings) pendingLine(vDevice.name, vReading),
    ]);
    pNote?.call('rattrapage de ${vDevice.name} : ${vReadings.length} relevé(s)');
    rCount += vReadings.length;
  }
  pNote?.call('rattrapage fini : $rCount relevé(s), ${vMissing.isEmpty ? 'complet' : 'incomplet'}');
  await pFiles.saveCatchUp(
    CatchUpResult(at: pNow, outage: pOutageText, count: rCount, missing: vMissing),
  );
  await pLog?.call(catchUpEndEntry(pStamp, rCount, vMissing));

  return rCount;
}
