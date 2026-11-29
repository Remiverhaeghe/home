import 'dart:io';

import '../logic/exchange_folder.dart';

/// Un fichier de relevés écrit par un autre appareil.
class ForeignExport {
  const ForeignExport({required this.tag, required this.text, required this.alertsText});

  final String tag;
  final String text;

  /// Alertes du même appareil, vides s'il n'en a pas déposé.
  final String alertsText;
}

/// Écrit [pName] dans [pFolder] sans jamais laisser un fichier à moitié écrit : le texte va dans un
/// fichier caché du même dossier, puis le renomme. Lève [FileSystemException] si le dossier est
/// refusé ou absent.
Future<void> writeInFolder(Directory pFolder, String pName, String pText) async {
  if (!await pFolder.exists()) {
    throw FileSystemException('dossier introuvable', pFolder.path);
  }
  final vTemp = File('${pFolder.path}/.$pName.tmp');
  await vTemp.writeAsString(pText, flush: true);
  await vTemp.rename('${pFolder.path}/$pName');
}

/// Fichiers de relevés des autres appareils (pas ceux de [pOwnTag]), avec leurs alertes.
Future<List<ForeignExport>> readForeign(Directory pFolder, String pOwnTag) async {
  if (!await pFolder.exists()) {
    throw FileSystemException('dossier introuvable', pFolder.path);
  }
  final rExports = <ForeignExport>[];
  await for (final vEntity in pFolder.list()) {
    if (vEntity is! File) {
      continue;
    }
    final vTag = exchangeTagOf(vEntity.uri.pathSegments.last);
    if (vTag == null || vTag == pOwnTag) {
      continue;
    }
    final vAlerts = File('${pFolder.path}/${alertsFileFor(vTag)}');
    rExports.add(
      ForeignExport(
        tag: vTag,
        text: await vEntity.readAsString(),
        alertsText: await vAlerts.exists() ? await vAlerts.readAsString() : '',
      ),
    );
  }
  rExports.sort((pA, pB) => pA.tag.compareTo(pB.tag));

  return rExports;
}
