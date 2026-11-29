import 'dart:io';

/// Fin du nom d'un fichier mis de côté parce qu'il était illisible.
const quarantineSuffix = '.abime';

/// Met [pFile] de côté sous le même nom suivi de [quarantineSuffix], pour que l'écriture suivante
/// n'écrase pas ce qui pourrait encore se récupérer. Une copie plus ancienne est remplacée.
Future<File?> quarantine(File pFile) async {
  try {
    final vTarget = File('${pFile.path}$quarantineSuffix');
    if (await vTarget.exists()) {
      await vTarget.delete();
    }

    return await pFile.rename(vTarget.path);
  } on FileSystemException {
    return null;
  }
}

/// Fichiers mis de côté dans [pFolder] : leurs noms, par ordre alphabétique.
Future<List<String>> quarantinedNames(Directory pFolder) async {
  final vNames = <String>[];
  await for (final vEntity in pFolder.list()) {
    if (vEntity is File && vEntity.path.endsWith(quarantineSuffix)) {
      vNames.add(vEntity.uri.pathSegments.last);
    }
  }

  return vNames..sort();
}

/// Efface les fichiers mis de côté de [pFolder] ; renvoie leur nombre.
Future<int> clearQuarantine(Directory pFolder) async {
  var vCount = 0;
  await for (final vEntity in pFolder.list()) {
    if (vEntity is File && vEntity.path.endsWith(quarantineSuffix)) {
      await vEntity.delete();
      vCount++;
    }
  }

  return vCount;
}
