import 'dart:io';

import '../../logic/alert_history.dart';
import '../../logic/climate_exchange.dart';
import '../../logic/exchange_folder.dart';
import '../../logic/home_mode.dart';
import '../../logic/pending_readings.dart';
import '../../storage/background_files.dart';
import '../../storage/detail_log.dart';
import '../../storage/exchange_folder_io.dart';
import '../../storage/file_sensor_store.dart';

/// Dépose les relevés et les alertes dans le dossier d'échange quand cet appareil est le relais, que
/// le dossier est choisi et que le dernier dépôt date. Les relevés sont ceux du fichier des capteurs
/// plus ceux que le service a pris depuis. Un échec est noté, jamais levé : il ne doit pas arrêter
/// les relevés. Renvoie vrai quand un dépôt vient d'être fait.
Future<bool> publishIfDue({
  required Directory pFolder,
  required DateTime pNow,
  DetailLog? pDetail,
}) async {
  final vFiles = BackgroundFiles(pFolder);
  if (await vFiles.homeMode() != HomeMode.relay) {
    return false;
  }
  final vTarget = await vFiles.exchangeFolder();
  if (vTarget == null) {
    return false;
  }
  final vState = await vFiles.exchangeState();
  if (!exchangeDue(vState.lastPublish, pNow)) {
    return false;
  }
  try {
    final vTag = await vFiles.deviceTag();
    final vSensors = applyPending(
      await FileSensorStore(File('${pFolder.path}/capteurs.json')).load(),
      await vFiles.peekPending(),
    );
    final vDirectory = Directory(vTarget);
    await writeInFolder(vDirectory, exchangeFileFor(vTag), exchangeJson(vSensors));
    await writeInFolder(
      vDirectory,
      alertsFileFor(vTag),
      alertHistoryText(await vFiles.loadAlertHistory()),
    );
    await vFiles.saveExchangeState(
      ExchangeState(
        lastPublish: pNow,
        lastRead: vState.lastRead,
        lastRelayReading: vState.lastRelayReading,
      ),
    );
    await pDetail?.note('echange', 'dépôt fait : ${vSensors.length} capteur(s)');

    return true;
  } on FileSystemException catch (pError) {
    final vProblem = folderProblem(pError.message, pError.osError?.errorCode);
    await vFiles.saveExchangeState(
      ExchangeState(
        lastPublish: vState.lastPublish,
        lastRead: vState.lastRead,
        lastRelayReading: vState.lastRelayReading,
        lastError: vProblem,
      ),
    );
    await pDetail?.note('echange', 'dépôt impossible : $vProblem');
  } on Object catch (pError) {
    await pDetail?.note('echange', 'dépôt en échec : ${pError.runtimeType}');
  }

  return false;
}
