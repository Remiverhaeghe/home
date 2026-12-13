import 'dart:io';

import '../logic/sensor_list.dart';
import 'atomic_write.dart';

/// Où vit l'affichage de la liste : un fichier sur le téléphone, ou la mémoire dans les tests.
abstract class ListPrefsStore {
  Future<ListPrefs> load();

  Future<void> save(ListPrefs pPrefs);
}

class MemoryListPrefsStore implements ListPrefsStore {
  MemoryListPrefsStore([this.saved = const ListPrefs()]);

  ListPrefs saved;

  @override
  Future<ListPrefs> load() async => saved;

  @override
  Future<void> save(ListPrefs pPrefs) async => saved = pPrefs;
}

/// Fichier `liste.json`, écrit sans risque de fichier à moitié écrit.
class FileListPrefsStore implements ListPrefsStore {
  FileListPrefsStore(this.file);

  final File file;

  @override
  Future<ListPrefs> load() async =>
      await file.exists() ? parseListPrefs(await file.readAsString()) : const ListPrefs();

  @override
  Future<void> save(ListPrefs pPrefs) async {
    await writeAtomically(file, listPrefsJson(pPrefs));
  }
}
