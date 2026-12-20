/// Envoi de nuit vers le PC : la sauvegarde et les journaux, une fois par jour, quand le réglage du
/// pont l'autorise. Appelé à chaque tour du relevé ; ne fait rien le reste du temps.
library;

import 'dart:convert';
import 'dart:io';

import '../../logic/pc_bridge.dart';
import '../../logic/pc_pack.dart';
import '../../net/pc_link.dart';
import '../../storage/pc_bridge_store.dart';
import '../../storage/pc_pack_files.dart';

/// Nom du fichier qui garde le jour du dernier envoi réussi.
const nightlyMarkerName = 'pont-pc-envoi-nuit.txt';

/// Envoie le dépôt de nuit s'il est dû. Rend le nombre de fichiers déposés, 0 si rien n'était à faire.
/// Un refus du PC (éteint, hors réseau) laisse le jour non marqué : le tour suivant réessaie. Un
/// échec s'arrête au premier fichier refusé, comme « Tout envoyer au PC ».
Future<int> sendNightlyIfDue({
  required Directory pFolder,
  required DateTime pNow,
  required PcLink pLink,
  void Function(String pLine)? pNote,
}) async {
  final vBridge = await FilePcBridgeStore(File('${pFolder.path}/pont-pc.json')).load();
  if (!vBridge.nightly || !vBridge.isValid) {
    return 0;
  }
  final vMarker = File('${pFolder.path}/$nightlyMarkerName');
  final vLast = vMarker.existsSync() ? DateTime.tryParse(vMarker.readAsStringSync().trim()) : null;
  if (!nightlyDue(pNow, vLast)) {
    return 0;
  }
  final vPack = buildPack(
    pNow: pNow,
    pReportName: '',
    pReport: '',
    pData: await readPackData(pFolder),
    pLogs: await readPackLogs(pFolder),
  ).where((pFile) => pFile.text.isNotEmpty);
  var rDone = 0;
  try {
    for (final vFile in vPack) {
      await pLink.send(vBridge, vFile.name, utf8.encode(vFile.text));
      rDone++;
    }
  } on PcLinkException catch (pError) {
    pNote?.call('envoi de nuit refusé : ${pError.reason}');

    return rDone;
  }
  await vMarker.writeAsString(pNow.toIso8601String(), flush: true);
  pNote?.call('envoi de nuit : $rDone fichier(s) déposé(s)');

  return rDone;
}
