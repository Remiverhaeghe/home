import 'dart:io';

import '../logic/clim_timers.dart';

/// Programmations horaires des clims (`programmations.json`).
abstract class ClimTimerStore {
  Future<List<ClimTimer>> load();

  Future<void> save(List<ClimTimer> pTimers);
}

class MemoryClimTimerStore implements ClimTimerStore {
  MemoryClimTimerStore([List<ClimTimer>? pSaved]) : saved = pSaved ?? [];

  List<ClimTimer> saved;

  @override
  Future<List<ClimTimer>> load() async => List.of(saved);

  @override
  Future<void> save(List<ClimTimer> pTimers) async => saved = List.of(pTimers);
}

/// Fichier écrit sans risque de fichier à moitié écrit ; un fichier absent ou abîmé donne une liste
/// vide. L'appli et le service d'arrière-plan lisent le même fichier.
class FileClimTimerStore implements ClimTimerStore {
  FileClimTimerStore(this.file);

  final File file;

  @override
  Future<List<ClimTimer>> load() async =>
      await file.exists() ? parseClimTimers(await file.readAsString()) : [];

  @override
  Future<void> save(List<ClimTimer> pTimers) async {
    final vTemp = File('${file.path}.tmp');
    await vTemp.writeAsString(climTimersJson(pTimers), flush: true);
    await vTemp.rename(file.path);
  }
}
