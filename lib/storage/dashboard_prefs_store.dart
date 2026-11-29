import 'dart:io';

import '../logic/dashboard_prefs.dart';

/// Où vit le choix de l'accueil : un fichier sur le téléphone, ou la mémoire dans les tests.
abstract class DashboardPrefsStore {
  Future<DashboardPrefs> load();

  Future<void> save(DashboardPrefs pPrefs);
}

class MemoryDashboardPrefsStore implements DashboardPrefsStore {
  MemoryDashboardPrefsStore([this.saved = const DashboardPrefs()]);

  DashboardPrefs saved;

  @override
  Future<DashboardPrefs> load() async => saved;

  @override
  Future<void> save(DashboardPrefs pPrefs) async => saved = pPrefs;
}

/// Fichier `accueil.json`, écrit sans risque de fichier à moitié écrit.
class FileDashboardPrefsStore implements DashboardPrefsStore {
  FileDashboardPrefsStore(this.file);

  final File file;

  @override
  Future<DashboardPrefs> load() async =>
      await file.exists() ? parseDashboardPrefs(await file.readAsString()) : const DashboardPrefs();

  @override
  Future<void> save(DashboardPrefs pPrefs) async {
    final vTemp = File('${file.path}.tmp');
    await vTemp.writeAsString(dashboardPrefsJson(pPrefs), flush: true);
    await vTemp.rename(file.path);
  }
}
