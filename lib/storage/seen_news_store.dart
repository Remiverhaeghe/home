import 'dart:io';

import '../logic/whats_new.dart';

/// Où l'appli retient les nouveautés déjà montrées : un fichier, ou la mémoire dans les tests.
abstract class SeenNewsStore {
  /// Nul tant que rien n'a été retenu (premier lancement).
  Future<Set<int>?> load();

  Future<void> save(Set<int> pSeen);
}

class MemorySeenNewsStore implements SeenNewsStore {
  MemorySeenNewsStore([this.saved]);

  Set<int>? saved;

  @override
  Future<Set<int>?> load() async => saved;

  @override
  Future<void> save(Set<int> pSeen) async => saved = pSeen;
}

/// Fichier `nouveautes-vues.json`, écrit sans risque de fichier à moitié écrit.
class FileSeenNewsStore implements SeenNewsStore {
  FileSeenNewsStore(this.file);

  final File file;

  @override
  Future<Set<int>?> load() async =>
      await file.exists() ? parseSeenNews(await file.readAsString()) : null;

  @override
  Future<void> save(Set<int> pSeen) async {
    final vTemp = File('${file.path}.tmp');
    await vTemp.writeAsString(seenNewsJson(pSeen), flush: true);
    await vTemp.rename(file.path);
  }
}
