import 'dart:io';

import '../logic/window_rules.dart';
import 'atomic_write.dart';

/// Où vivent les seuils de fenêtre : un fichier sur le téléphone, ou la mémoire dans les tests.
abstract class WindowRulesStore {
  Future<WindowRules> load();

  Future<void> save(WindowRules pRules);
}

class MemoryWindowRulesStore implements WindowRulesStore {
  MemoryWindowRulesStore([this.saved = const WindowRules()]);

  WindowRules saved;

  @override
  Future<WindowRules> load() async => saved;

  @override
  Future<void> save(WindowRules pRules) async => saved = pRules;
}

/// Fichier `fenetres.json`, écrit sans risque de fichier à moitié écrit.
class FileWindowRulesStore implements WindowRulesStore {
  FileWindowRulesStore(this.file);

  final File file;

  @override
  Future<WindowRules> load() async =>
      await file.exists() ? parseWindowRules(await file.readAsString()) : const WindowRules();

  @override
  Future<void> save(WindowRules pRules) async {
    await writeAtomically(file, windowRulesJson(pRules));
  }
}
