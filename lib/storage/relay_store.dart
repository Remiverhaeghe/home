import 'dart:io';

import '../logic/relay.dart';
import '../logic/relay_state.dart';

/// Où vivent les boutons à relais : un fichier sur le téléphone, ou la mémoire dans les tests.
abstract class RelayStore {
  Future<List<RelayButton>> load();

  Future<void> save(List<RelayButton> pButtons);
}

class MemoryRelayStore implements RelayStore {
  MemoryRelayStore([List<RelayButton>? pButtons]) : saved = pButtons ?? [];

  List<RelayButton> saved;

  @override
  Future<List<RelayButton>> load() async => saved;

  @override
  Future<void> save(List<RelayButton> pButtons) async => saved = pButtons;
}

/// Fichier `relais.json` sur le téléphone, écrit sans risque de fichier à moitié écrit.
class FileRelayStore implements RelayStore {
  FileRelayStore(this.file);

  final File file;

  @override
  Future<List<RelayButton>> load() async =>
      await file.exists() ? parseRelays(await file.readAsString()) : [];

  @override
  Future<void> save(List<RelayButton> pButtons) async {
    final vTemp = File('${file.path}.tmp');
    await vTemp.writeAsString(relaysJson(pButtons), flush: true);
    await vTemp.rename(file.path);
  }
}

/// Où vivent les positions estimées des boutons : un fichier, ou la mémoire dans les tests.
abstract class RelayStateStore {
  Future<Map<String, RelayHistory>> load();

  Future<void> save(Map<String, RelayHistory> pHistories);
}

class MemoryRelayStateStore implements RelayStateStore {
  MemoryRelayStateStore([Map<String, RelayHistory>? pHistories]) : saved = pHistories ?? {};

  Map<String, RelayHistory> saved;

  @override
  Future<Map<String, RelayHistory>> load() async => saved;

  @override
  Future<void> save(Map<String, RelayHistory> pHistories) async => saved = pHistories;
}

/// Fichier `relais-etat.json` sur le téléphone, écrit sans risque de fichier à moitié écrit.
class FileRelayStateStore implements RelayStateStore {
  FileRelayStateStore(this.file);

  final File file;

  @override
  Future<Map<String, RelayHistory>> load() async =>
      await file.exists() ? parseRelayState(await file.readAsString()) : {};

  @override
  Future<void> save(Map<String, RelayHistory> pHistories) async {
    final vTemp = File('${file.path}.tmp');
    await vTemp.writeAsString(relayStateJson(pHistories), flush: true);
    await vTemp.rename(file.path);
  }
}
