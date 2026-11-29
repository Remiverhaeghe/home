import 'dart:io';

import '../logic/site_budget.dart';

/// Où vit le budget de chantier : un fichier sur le téléphone, ou la mémoire dans les tests.
abstract class SiteBudgetStore {
  Future<List<BudgetItem>> load();

  Future<void> save(List<BudgetItem> pItems);
}

class MemorySiteBudgetStore implements SiteBudgetStore {
  MemorySiteBudgetStore([List<BudgetItem>? pItems]) : saved = pItems ?? [];

  List<BudgetItem> saved;

  @override
  Future<List<BudgetItem>> load() async => [...saved];

  @override
  Future<void> save(List<BudgetItem> pItems) async => saved = [...pItems];
}

/// Fichier `budget-chantier.json`, écrit sans risque de fichier à moitié écrit.
class FileSiteBudgetStore implements SiteBudgetStore {
  FileSiteBudgetStore(this.file);

  final File file;

  @override
  Future<List<BudgetItem>> load() async =>
      await file.exists() ? parseSiteBudget(await file.readAsString()) : [];

  @override
  Future<void> save(List<BudgetItem> pItems) async {
    final vTemp = File('${file.path}.tmp');
    await vTemp.writeAsString(siteBudgetJson(pItems), flush: true);
    await vTemp.rename(file.path);
  }
}
