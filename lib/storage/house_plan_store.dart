import 'dart:io';
import 'dart:typed_data';

import '../logic/house_plan.dart';

/// Où vit le plan de la maison : un fichier sur le téléphone, ou la mémoire dans les tests.
abstract class HousePlanStore {
  /// Le plan enregistré, null tant que rien n'a été enregistré.
  Future<HousePlan?> load();

  Future<void> save(HousePlan pPlan);

  /// Image de fond du plan, null quand il n'y en a pas.
  Future<Uint8List?> loadBackdrop();

  /// Garde l'image de fond, ou la supprime avec null.
  Future<void> saveBackdrop(Uint8List? pBytes);
}

class MemoryHousePlanStore implements HousePlanStore {
  MemoryHousePlanStore([this.saved]);

  HousePlan? saved;

  @override
  Future<HousePlan?> load() async => saved;

  @override
  Future<void> save(HousePlan pPlan) async => saved = pPlan;

  Uint8List? backdrop;

  @override
  Future<Uint8List?> loadBackdrop() async => backdrop;

  @override
  Future<void> saveBackdrop(Uint8List? pBytes) async => backdrop = pBytes;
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

  /// L'image vit à côté du plan, dans `plan-fond.img`.
  File get _image => File('${file.parent.path}/plan-fond.img');

  @override
  Future<Uint8List?> loadBackdrop() async => await _image.exists() ? _image.readAsBytes() : null;

  @override
  Future<void> saveBackdrop(Uint8List? pBytes) async {
    if (pBytes == null) {
      if (await _image.exists()) {
        await _image.delete();
      }

      return;
    }
    await _image.writeAsBytes(pBytes, flush: true);
  }
}
