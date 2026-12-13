import 'dart:io';

import '../logic/site_budget.dart';
import 'atomic_write.dart';

/// Où vit le budget de chantier : un fichier sur le téléphone, ou la mémoire dans les tests.
abstract class SiteBudgetStore {
  Future<SiteBudgetData> load();

  Future<void> save(SiteBudgetData pData);
}

class MemorySiteBudgetStore implements SiteBudgetStore {
  MemorySiteBudgetStore([this.saved = const SiteBudgetData()]);

  SiteBudgetData saved;

  @override
  Future<SiteBudgetData> load() async => saved;

  @override
  Future<void> save(SiteBudgetData pData) async => saved = pData;
}

/// Fichier `budget-chantier.json`, écrit sans risque de fichier à moitié écrit.
class FileSiteBudgetStore implements SiteBudgetStore {
  FileSiteBudgetStore(this.file);

  final File file;

  @override
  Future<SiteBudgetData> load() async =>
      await file.exists() ? parseSiteBudget(await file.readAsString()) : const SiteBudgetData();

  @override
  Future<void> save(SiteBudgetData pData) async {
    await writeAtomically(file, siteBudgetJson(pData));
  }
}
