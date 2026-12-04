import 'dart:io';

import '../logic/house_plan.dart';

/// Où vit le plan de la maison : un fichier sur le téléphone, ou la mémoire dans les tests.
abstract class HousePlanStore {
  /// Le plan enregistré, null tant que rien n'a été enregistré.
  Future<HousePlan?> load();

  Future<void> save(HousePlan pPlan);
}

class MemoryHousePlanStore implements HousePlanStore {
  MemoryHousePlanStore([this.saved]);

  HousePlan? saved;

  @override
  Future<HousePlan?> load() async => saved;

  @override
  Future<void> save(HousePlan pPlan) async => saved = pPlan;
}

/// Fichier `plan-maison.json`, écrit sans risque de fichier à moitié écrit.
class FileHousePlanStore implements HousePlanStore {
  FileHousePlanStore(this.file);

  final File file;

  @override
  Future<HousePlan?> load() async =>
      await file.exists() ? parseHousePlan(await file.readAsString()) : null;

  @override
  Future<void> save(HousePlan pPlan) async {
    final vTemp = File('${file.path}.tmp');
    await vTemp.writeAsString(housePlanJson(pPlan), flush: true);
    await vTemp.rename(file.path);
  }
}
