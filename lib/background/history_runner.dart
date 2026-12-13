/// Récupération planifiée de l'historique : une fois par soir, à partir de l'heure choisie, le
/// service relit l'historique de chaque TP357S suivi et le dépose dans un fichier que l'appli range
/// à son prochain lancement. Appelé à chaque tour du relevé ; ne fait rien le reste du temps.
library;

import '../ble/tp357_link.dart';
import '../logic/history_schedule.dart';
import '../logic/pending_readings.dart';
import '../logic/tp357s.dart';
import '../logic/tp357s_history.dart';
import '../storage/background_files.dart';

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
  var rCount = 0;
  var vAll = true;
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
      pNote?.call('historique de ${vDevice.name} en échec : ${pError.runtimeType}');
    }
    if (!vCompleted) {
      vAll = false;
      pNote?.call('historique de ${vDevice.name} incomplet');
      continue;
    }
    final vReadings = readingsFromProbe(vLines, vWindows, pNow);
    await pFiles.appendHistory([
      for (final vReading in vReadings) pendingLine(vDevice.name, vReading),
    ]);
    rCount += vReadings.length;
  }
  if (vAll) {
    await pFiles.markHistoryDone(pNow);
  }
  pNote?.call('historique planifié : $rCount relevé(s), ${vAll ? 'complet' : 'incomplet'}');

  return rCount;
}
