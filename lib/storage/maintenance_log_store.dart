import 'dart:io';

import '../logic/maintenance_log.dart';
import 'atomic_write.dart';

/// Fichier `carnet-entretien.json`, écrit sans risque de fichier à moitié écrit.
class MaintenanceLogStore {
  MaintenanceLogStore(Directory pFolder) : file = File('${pFolder.path}/carnet-entretien.json');

  final File file;

  Future<List<MaintenanceEntry>> load() async =>
      await file.exists() ? parseMaintenanceLog(await file.readAsString()) : [];

  Future<void> save(List<MaintenanceEntry> pLog) async {
    await writeAtomically(file, maintenanceLogJson(pLog));
  }
}
