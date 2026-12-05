import 'dart:io';

import '../logic/pc_pack.dart';
import 'backup_files.dart';

/// Texte des journaux présents dans le dossier de l'appli, sous leur nom de fichier.
Future<Map<String, String>> readPackLogs(Directory pFolder) async {
  final rLogs = <String, String>{};
  for (final vName in packLogNames) {
    final vFile = File('${pFolder.path}/$vName');
    if (await vFile.exists()) {
      rLogs[vName] = await vFile.readAsString();
    }
  }

  return rLogs;
}

/// Fichiers de données de l'appli, pour la sauvegarde et le fichier d'échange.
Future<Map<String, String>> readPackData(Directory pFolder) => BackupFiles(pFolder).collect();
