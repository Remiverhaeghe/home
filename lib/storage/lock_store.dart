import 'dart:io';

import '../logic/app_lock.dart';

/// Verrou de l'appli rangé sur le téléphone ; null quand aucun code n'est réglé.
abstract class LockStore {
  Future<LockData?> load();

  Future<void> save(LockData? pData);
}

class MemoryLockStore implements LockStore {
  MemoryLockStore([this.saved]);

  LockData? saved;

  @override
  Future<LockData?> load() async => saved;

  @override
  Future<void> save(LockData? pData) async => saved = pData;
}

/// Fichier `verrou.json` dans le dossier privé de l'appli.
class FileLockStore implements LockStore {
  FileLockStore(Directory pFolder) : _file = File('${pFolder.path}/verrou.json');

  final File _file;

  @override
  Future<LockData?> load() async {
    if (!await _file.exists()) {
      return null;
    }

    return parseLock(await _file.readAsString());
  }

  @override
  Future<void> save(LockData? pData) async {
    if (pData == null) {
      if (await _file.exists()) {
        await _file.delete();
      }

      return;
    }
    await _file.writeAsString(lockJson(pData), flush: true);
  }
}

/// Lecture seule : un fichier vide `lecture-seule` signale qu'elle est active.
abstract class ReadOnlyStore {
  Future<bool> load();

  Future<void> save({required bool pOn});
}

class MemoryReadOnlyStore implements ReadOnlyStore {
  MemoryReadOnlyStore({this.on = false});

  bool on;

  @override
  Future<bool> load() async => on;

  @override
  Future<void> save({required bool pOn}) async => on = pOn;
}

class FileReadOnlyStore implements ReadOnlyStore {
  FileReadOnlyStore(Directory pFolder) : _file = File('${pFolder.path}/lecture-seule');

  final File _file;

  @override
  Future<bool> load() => _file.exists();

  @override
  Future<void> save({required bool pOn}) async {
    if (pOn) {
      await _file.writeAsString('1', flush: true);
    } else if (await _file.exists()) {
      await _file.delete();
    }
  }
}
