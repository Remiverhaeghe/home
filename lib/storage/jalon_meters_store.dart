import 'dart:io';

import '../logic/jalon_meters.dart';
import 'atomic_write.dart';

/// Relevés du compteur d'électricité repris d'un fichier de Jalon, rangés sur le téléphone.
abstract class JalonMetersStore {
  Future<List<MeterPoint>> load();

  Future<void> save(List<MeterPoint> pPoints);
}

class MemoryJalonMetersStore implements JalonMetersStore {
  MemoryJalonMetersStore([this.saved = const []]);

  List<MeterPoint> saved;

  @override
  Future<List<MeterPoint>> load() async => saved;

  @override
  Future<void> save(List<MeterPoint> pPoints) async => saved = pPoints;
}

/// Fichier `compteur-jalon.json` dans le dossier privé de l'appli.
class FileJalonMetersStore implements JalonMetersStore {
  FileJalonMetersStore(Directory pFolder) : _file = File('${pFolder.path}/compteur-jalon.json');

  final File _file;

  @override
  Future<List<MeterPoint>> load() async =>
      await _file.exists() ? parseMeterPoints(await _file.readAsString()) : const [];

  @override
  Future<void> save(List<MeterPoint> pPoints) => writeAtomically(_file, meterPointsJson(pPoints));
}
