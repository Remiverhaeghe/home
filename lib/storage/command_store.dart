import 'dart:io';

import '../logic/command_history.dart';

/// Où vit l'historique des commandes : un fichier sur le téléphone, ou la mémoire dans les tests.
abstract class CommandStore {
  Future<List<CommandEntry>> load();

  Future<void> save(List<CommandEntry> pHistory);
}

class MemoryCommandStore implements CommandStore {
  MemoryCommandStore([List<CommandEntry>? pHistory]) : saved = pHistory ?? [];

  List<CommandEntry> saved;

  @override
  Future<List<CommandEntry>> load() async => saved;

  @override
  Future<void> save(List<CommandEntry> pHistory) async => saved = pHistory;
}

/// Fichier `commandes.json`, écrit sans risque de fichier à moitié écrit.
class FileCommandStore implements CommandStore {
  FileCommandStore(this.file);

  final File file;

  @override
  Future<List<CommandEntry>> load() async =>
      await file.exists() ? parseCommandHistory(await file.readAsString()) : [];

  @override
  Future<void> save(List<CommandEntry> pHistory) async {
    final vTemp = File('${file.path}.tmp');
    await vTemp.writeAsString(commandHistoryJson(pHistory), flush: true);
    await vTemp.rename(file.path);
  }
}
