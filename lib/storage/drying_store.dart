import 'dart:io';

import '../logic/drying.dart';

/// Où vit le suivi de séchage : un fichier sur le téléphone, ou la mémoire dans les tests.
abstract class DryingStore {
  Future<Map<String, DateTime>> load();

  Future<void> save(Map<String, DateTime> pWatched);
}

class MemoryDryingStore implements DryingStore {
  MemoryDryingStore([Map<String, DateTime>? pSaved]) : saved = pSaved ?? {};

  Map<String, DateTime> saved;

  @override
  Future<Map<String, DateTime>> load() async => {...saved};

  @override
  Future<void> save(Map<String, DateTime> pWatched) async => saved = {...pWatched};
}

/// Fichier `sechage.json`, écrit sans risque de fichier à moitié écrit.
class FileDryingStore implements DryingStore {
  FileDryingStore(this.file);

  final File file;

  @override
  Future<Map<String, DateTime>> load() async =>
      await file.exists() ? parseDrying(await file.readAsString()) : {};

  @override
  Future<void> save(Map<String, DateTime> pWatched) async {
    final vTemp = File('${file.path}.tmp');
    await vTemp.writeAsString(dryingJson(pWatched), flush: true);
    await vTemp.rename(file.path);
  }
}
