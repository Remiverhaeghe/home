import 'dart:convert';
import 'dart:io';

/// Jour de la dernière exécution de chaque scène à heure fixe, pour ne la jouer qu'une fois par
/// jour même quand l'appli et le service de relevé la voient tous les deux.
abstract class SceneRunsStore {
  Future<Map<String, String>> load();

  Future<void> save(Map<String, String> pRuns);
}

class MemorySceneRunsStore implements SceneRunsStore {
  MemorySceneRunsStore([Map<String, String>? pSaved]) : saved = pSaved ?? {};

  Map<String, String> saved;

  @override
  Future<Map<String, String>> load() async => Map.of(saved);

  @override
  Future<void> save(Map<String, String> pRuns) async => saved = Map.of(pRuns);
}

/// Fichier `scenes-heure.json`, écrit sans risque de fichier à moitié écrit ; un fichier abîmé
/// redonne une liste vide.
class FileSceneRunsStore implements SceneRunsStore {
  FileSceneRunsStore(this.file);

  final File file;

  @override
  Future<Map<String, String>> load() async {
    if (!await file.exists()) {
      return {};
    }
    try {
      final vRoot = jsonDecode(await file.readAsString());
      if (vRoot is! Map<String, dynamic>) {
        return {};
      }

      return {
        for (final vEntry in vRoot.entries)
          if (vEntry.value is String) vEntry.key: vEntry.value as String,
      };
    } on FormatException {
      return {};
    }
  }

  @override
  Future<void> save(Map<String, String> pRuns) async {
    final vTemp = File('${file.path}.tmp');
    await vTemp.writeAsString(jsonEncode(pRuns), flush: true);
    await vTemp.rename(file.path);
  }
}
