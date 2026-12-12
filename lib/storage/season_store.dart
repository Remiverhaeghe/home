import 'dart:io';

import '../logic/heating_more.dart';
import 'atomic_write.dart';

/// Saisons de chauffe gardées et objectif de dépense, rangés sur le téléphone.
abstract class SeasonStore {
  Future<SeasonData> load();

  Future<void> save(SeasonData pData);
}

class MemorySeasonStore implements SeasonStore {
  MemorySeasonStore([this.saved = const SeasonData()]);

  SeasonData saved;

  @override
  Future<SeasonData> load() async => saved;

  @override
  Future<void> save(SeasonData pData) async => saved = pData;
}

/// Fichier `saisons.json` dans le dossier privé de l'appli.
class FileSeasonStore implements SeasonStore {
  FileSeasonStore(Directory pFolder) : _file = File('${pFolder.path}/saisons.json');

  final File _file;

  @override
  Future<SeasonData> load() async =>
      await _file.exists() ? parseSeasonData(await _file.readAsString()) : const SeasonData();

  @override
  Future<void> save(SeasonData pData) async {
    await writeAtomically(_file, seasonDataJson(pData));
  }
}
