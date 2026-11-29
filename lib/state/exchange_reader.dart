import 'dart:io';

import '../background/alert_notifier.dart';
import '../logic/alert_history.dart';
import '../logic/climate_exchange.dart';
import '../logic/exchange_folder.dart';
import '../storage/background_files.dart';
import '../storage/detail_log.dart';
import '../storage/exchange_folder_io.dart';
import 'sensors_controller.dart';

/// Ce que la lecture du dossier a rapporté.
class ExchangeReadResult {
  const ExchangeReadResult({this.devices = 0, this.sensors = 0, this.alerts = 0, this.problem});

  /// Appareils dont un fichier a été lu.
  final int devices;
  final int sensors;

  /// Alertes nouvelles montrées.
  final int alerts;

  /// Motif de l'échec, null quand la lecture a abouti.
  final String? problem;
}

/// Relit les fichiers des autres appareils : range leurs relevés dans les capteurs, sans doublon, et
/// montre les alertes déposées depuis la dernière lecture. Ne fait rien sans dossier choisi.
/// Un échec est noté dans le journal et dans l'état, jamais levé.
Future<ExchangeReadResult> readExchangeFolder({
  required BackgroundFiles pFiles,
  required SensorsController pSensors,
  required DateTime pNow,
  AlertNotifier? pNotifier,
  DetailLog? pDetail,
}) async {
  final vTarget = await pFiles.exchangeFolder();
  if (vTarget == null) {
    return const ExchangeReadResult();
  }
  final vState = await pFiles.exchangeState();
  try {
    final vExports = await readForeign(Directory(vTarget), await pFiles.deviceTag());
    var vSensors = 0;
    DateTime? vRelayReading = vState.lastRelayReading;
    final vAlerts = <AlertEntry>[];
    for (final vExport in vExports) {
      final vCount = await pSensors.importText(vExport.text);
      if (vCount == null) {
        await pDetail?.note('echange', 'fichier de ${vExport.tag} refusé : ${pSensors.problem}');
        continue;
      }
      vSensors += vCount;
      final vLatest = latestReading(parseExchange(vExport.text));
      if (vLatest != null && (vRelayReading == null || vLatest.isAfter(vRelayReading))) {
        vRelayReading = vLatest;
      }
      vAlerts.addAll(parseAlertHistory(vExport.alertsText));
    }
    final vSeen = await pFiles.exchangeAlertsSeen();
    final vNew = unseenAlerts(vAlerts, vSeen);
    if (vAlerts.isNotEmpty) {
      final vNewest = vAlerts
          .map((pEntry) => pEntry.at)
          .reduce((pA, pB) => pA.isAfter(pB) ? pA : pB);
      await pFiles.setExchangeAlertsSeen(vNewest);
    } else if (vSeen == null) {
      await pFiles.setExchangeAlertsSeen(pNow);
    }
    if (vNew.isNotEmpty) {
      await pNotifier?.show([for (final vEntry in vNew) alertOf(vEntry)]);
    }
    await pFiles.saveExchangeState(
      ExchangeState(
        lastPublish: vState.lastPublish,
        lastRead: pNow,
        lastRelayReading: vRelayReading,
      ),
    );
    await pDetail?.note(
      'echange',
      'lecture faite : ${vExports.length} appareil(s), $vSensors capteur(s), ${vNew.length} alerte(s) nouvelle(s)',
    );

    return ExchangeReadResult(devices: vExports.length, sensors: vSensors, alerts: vNew.length);
  } on FileSystemException catch (pError) {
    final vProblem = folderProblem(pError.message, pError.osError?.errorCode);
    await pFiles.saveExchangeState(
      ExchangeState(
        lastPublish: vState.lastPublish,
        lastRead: vState.lastRead,
        lastRelayReading: vState.lastRelayReading,
        lastError: vProblem,
      ),
    );
    await pDetail?.note('echange', 'lecture impossible : $vProblem');

    return ExchangeReadResult(problem: vProblem);
  }
}
