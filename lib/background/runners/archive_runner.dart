import 'dart:io';

import '../../logic/archive_check.dart';
import '../../logic/archive_crypto.dart';
import '../../logic/backup.dart';
import '../../storage/background_files.dart';

/// Une archive par semaine, et les quatre dernières gardées.
const archiveEveryDays = 7;
const archiveKeep = 4;

String _stamp(DateTime pAt) =>
    '${pAt.year.toString().padLeft(4, '0')}-${pAt.month.toString().padLeft(2, '0')}-'
    '${pAt.day.toString().padLeft(2, '0')}';

/// Archives présentes, de la plus ancienne à la plus récente (le nom porte la date).
List<File> _archives(Directory pFolder) {
  final vFolder = Directory('${pFolder.path}/archives');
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

/// Écrit l'archive datée de la configuration et des relevés quand elle est voulue et que la
/// dernière a plus de [archiveEveryDays] jours. Avec une clé publique rangée, l'archive est
/// chiffrée. Le mot de passe du poêle n'y entre jamais : une archive automatique traîne dans le
/// dossier de l'appli, la sauvegarde à la main reste le seul fichier qui le contient. Renvoie vrai
/// quand une archive vient d'être écrite.
Future<bool> archiveIfDue({required Directory pFolder, required DateTime pNow}) async {
  if (!await BackgroundFiles(pFolder).archiveEnabled()) {
    return false;
  }
  final vExisting = _archives(pFolder);
  if (vExisting.isNotEmpty) {
    final vName = vExisting.last.uri.pathSegments.last;
    final vLast = DateTime.tryParse(vName.substring(5, 15));
    if (vLast != null && pNow.difference(vLast).inDays < archiveEveryDays) {
      return false;
    }
  }
  final vFiles = <String, String>{};
  for (final vName in backupFileNames.where((pName) => pName != 'poele.json')) {
    final vFile = File('${pFolder.path}/$vName');
    if (await vFile.exists()) {
      vFiles[vName] = await vFile.readAsString();
    }
  }
  if (vFiles.isEmpty) {
    return false;
  }
  final vTarget = File('${pFolder.path}/archives/home-${_stamp(pNow)}.json');
  await vTarget.parent.create(recursive: true);
  final vPlain = backupJson(vFiles, pNow);
  final vKey = await BackgroundFiles(pFolder).archiveKey();
  List<String> vProblems;
  if (vKey == null) {
    await vTarget.writeAsString(vPlain, flush: true);
    // Une archive qu'on n'a jamais relue peut être vide sans qu'on le sache : on la relit
    vProblems = archiveProblems(await vTarget.readAsString(), vFiles);
  } else {
    // Sans la clé de récupération, l'appli ne peut pas relire l'archive chiffrée : on vérifie le
    // texte avant de le chiffrer, puis que le fichier écrit est bien une enveloppe chiffrée
    vProblems = archiveProblems(vPlain, vFiles);
    await vTarget.writeAsString(await encryptArchive(vPlain, vKey), flush: true);
    if (!isEncryptedArchive(await vTarget.readAsString())) {
      vProblems = [...vProblems, 'archive'];
    }
  }
  await BackgroundFiles(pFolder).saveArchiveReport(
    ArchiveReport(at: pNow, files: vFiles.length - vProblems.length, problems: vProblems),
  );
  final vAll = _archives(pFolder);
  for (final vOld in vAll.take(vAll.length > archiveKeep ? vAll.length - archiveKeep : 0)) {
    await vOld.delete();
  }

  return true;
}
