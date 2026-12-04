import 'dart:io';

import '../logic/place_list.dart';

/// Où vit la liste des lieux : un fichier sur le téléphone, ou la mémoire dans les tests.
abstract class PlaceListStore {
  /// La liste enregistrée, null tant que rien n'a été enregistré.
  Future<PlaceList?> load();

  Future<void> save(PlaceList pList);
}

class MemoryPlaceListStore implements PlaceListStore {
  MemoryPlaceListStore([this.saved]);

  PlaceList? saved;

  @override
  Future<PlaceList?> load() async => saved;

  @override
  Future<void> save(PlaceList pList) async => saved = pList;
}

/// Fichier `lieux.json`, écrit sans risque de fichier à moitié écrit.
class FilePlaceListStore implements PlaceListStore {
  FilePlaceListStore(this.file);

  final File file;

  @override
  Future<PlaceList?> load() async =>
      await file.exists() ? parsePlaceList(await file.readAsString()) : null;

  @override
  Future<void> save(PlaceList pList) async {
    final vTemp = File('${file.path}.tmp');
    await vTemp.writeAsString(placeListJson(pList), flush: true);
    await vTemp.rename(file.path);
  }
}
