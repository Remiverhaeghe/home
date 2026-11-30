import 'dart:io';

import '../logic/maintenance_log.dart';

/// Fichier `carnet-entretien.json`, écrit sans risque de fichier à moitié écrit.
class MaintenanceLogStore {
  MaintenanceLogStore(Directory pFolder) : file = File('${pFolder.path}/carnet-entretien.json');

  final File file;

  Future<List<MaintenanceEntry>> load() async =>
      await file.exists() ? parseMaintenanceLog(await file.readAsString()) : [];

  Future<void> save(List<MaintenanceEntry> pLog) async {
    final vTemp = File('${file.path}.tmp');
    await vTemp.writeAsString(maintenanceLogJson(pLog), flush: true);
    await vTemp.rename(file.path);
  }
}
