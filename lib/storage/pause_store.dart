import 'dart:io';

import '../logic/plan_pause.dart';

/// Où vit la fin de la pause du plan : `pause-plan.json` sur le téléphone, partagé avec le service
/// d'arrière-plan ; la mémoire dans les tests.
abstract class PauseStore {
  Future<DateTime?> load();

  /// Écrit la fin de pause, ou efface la pause avec null.
  Future<void> save(DateTime? pUntil);
}

class MemoryPauseStore implements PauseStore {
  MemoryPauseStore([this.saved]);

  DateTime? saved;

  @override
  Future<DateTime?> load() async => saved;

  @override
  Future<void> save(DateTime? pUntil) async => saved = pUntil;
}

class FilePauseStore implements PauseStore {
  FilePauseStore(this.directory);

  final Directory directory;

  File get _file => File('${directory.path}/pause-plan.json');

  @override
  Future<DateTime?> load() async =>
      await _file.exists() ? parsePause(await _file.readAsString()) : null;

  @override
  Future<void> save(DateTime? pUntil) async {
    if (pUntil == null) {
      if (await _file.exists()) {
        await _file.delete();
      }

      return;
    }
    final vTemp = File('${_file.path}.tmp');
    await vTemp.writeAsString(pauseJson(pUntil), flush: true);
    await vTemp.rename(_file.path);
  }
}
