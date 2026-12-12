import 'dart:io';

import '../logic/backup.dart';
import '../logic/climate_exchange.dart';
import '../logic/data_tools.dart';

/// Lecture et écriture des fichiers de données dans le dossier de l'appli, pour la sauvegarde.
class BackupFiles {
  BackupFiles(this.folder);

  final Directory folder;

  /// Texte de chaque fichier de données présent.
  Future<Map<String, String>> collect() async {
    final rFiles = <String, String>{};
    for (final vName in backupFileNames) {
      final vFile = File('${folder.path}/$vName');
      if (await vFile.exists()) {
        rFiles[vName] = await vFile.readAsString();
      }
    }

    return rFiles;
  }

  /// Date de la dernière sauvegarde enregistrée par l'appli, null s'il n'y en a pas ou si le
  /// fichier est illisible.
  Future<DateTime?> lastBackup() async {
    final vFile = File('${folder.path}/derniere-sauvegarde.txt');
    if (!await vFile.exists()) {
      return null;
    }

    return DateTime.tryParse((await vFile.readAsString()).trim());
  }

  Future<void> markBackup(DateTime pAt) async {
    final vTemp = File('${folder.path}/derniere-sauvegarde.txt.tmp');
    await vTemp.writeAsString(pAt.toIso8601String(), flush: true);
    await vTemp.rename('${folder.path}/derniere-sauvegarde.txt');
  }

  /// Remplace les fichiers par ceux de la sauvegarde. Chaque fichier remplacé est d'abord copié en
  /// `.avant`, puis le nouveau est écrit sans risque de fichier à moitié écrit. Renvoie le nombre
  /// de fichiers écrits.
  Future<int> restore(Map<String, String> pFiles) async {
    var rCount = 0;
    for (final vEntry in pFiles.entries) {
      if (!backupFileNames.contains(vEntry.key)) {
        continue;
      }
      final vFile = File('${folder.path}/${vEntry.key}');
      if (await vFile.exists()) {
        await vFile.copy('${vFile.path}.avant');
      }
      final vTemp = File('${vFile.path}.tmp');
      await vTemp.writeAsString(vEntry.value, flush: true);
      await vTemp.rename(vFile.path);
      rCount++;
    }

    return rCount;
  }

  /// Archives automatiques présentes, de la plus ancienne à la plus récente (le nom porte la date).
  List<File> archiveFiles() {
    final vFolder = Directory('${folder.path}/archives');
    if (!vFolder.existsSync()) {
      return [];
    }

    return vFolder
        .listSync()
        .whereType<File>()
        .where((pFile) => RegExp(r'home-\d{4}-\d{2}-\d{2}\.json$').hasMatch(pFile.path))
        .toList()
      ..sort((pA, pB) => pA.path.compareTo(pB.path));
  }

  /// Texte de l'archive automatique la plus récente, null s'il n'y en a pas encore.
  Future<String?> latestArchive() async {
    final vFiles = archiveFiles();

    return vFiles.isEmpty ? null : vFiles.last.readAsString();
  }

  /// Jour (d'après le nom) et texte de l'archive la plus récente, null s'il n'y en a pas.
  Future<({DateTime day, String text})?> latestArchiveDated() async {
    final vFiles = archiveFiles();
    if (vFiles.isEmpty) {
      return null;
    }
    final vName = vFiles.last.uri.pathSegments.last;
    final vDay = DateTime.tryParse(vName.substring(5, 15));

    return vDay == null ? null : (day: vDay, text: await vFiles.last.readAsString());
  }

  /// Nombre et poids des archives automatiques.
  Future<({int count, int bytes})> archiveWeight() async {
    var vBytes = 0;
    final vFiles = archiveFiles();
    for (final vFile in vFiles) {
      vBytes += await vFile.length();
    }

    return (count: vFiles.length, bytes: vBytes);
  }

  /// Ne garde que les [pKeep] archives les plus récentes ; renvoie le nombre d'archives retirées.
  Future<int> trimArchives(int pKeep) async {
    final vFiles = archiveFiles();
    final vOld = vFiles.take(vFiles.length > pKeep ? vFiles.length - pKeep : 0).toList();
    for (final vFile in vOld) {
      await vFile.delete();
    }

    return vOld.length;
  }

  /// Retire de `capteurs.json` les relevés d'avant [pBefore] et renvoie leur nombre. Le fichier
  /// n'est réécrit que s'il y a quelque chose à retirer ; un fichier abîmé n'est pas touché.
  Future<int> purge(DateTime pBefore) async {
    final vFile = File('${folder.path}/capteurs.json');
    if (!await vFile.exists()) {
      return 0;
    }
    final Purge vPurged;
    try {
      vPurged = purgeReadings(parseExchange(await vFile.readAsString()), pBefore);
    } on ExchangeException {
      return 0;
    }
    if (vPurged.removed == 0) {
      return 0;
    }
    await vFile.copy('${vFile.path}.avant');
    final vTemp = File('${vFile.path}.tmp');
    await vTemp.writeAsString(exchangeJson(vPurged.sensors), flush: true);
    await vTemp.rename(vFile.path);

    return vPurged.removed;
  }
}
