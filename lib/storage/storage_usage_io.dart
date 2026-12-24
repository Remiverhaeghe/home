import 'dart:io';

/// Taille de chaque fichier du dossier privé de l'appli, par nom (sans entrer dans les sous-dossiers).
Future<Map<String, int>> folderFileSizes(Directory pFolder) async {
  final rSizes = <String, int>{};
  if (!await pFolder.exists()) {
    return rSizes;
  }
  await for (final vEntity in pFolder.list(followLinks: false)) {
    if (vEntity is File) {
      try {
        rSizes[vEntity.uri.pathSegments.last] = await vEntity.length();
      } on FileSystemException {
        // Un fichier qui disparaît pendant le calcul ne compte pas
      }
    }
  }

  return rSizes;
}
