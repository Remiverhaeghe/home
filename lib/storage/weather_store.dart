import 'dart:io';

import '../logic/reading.dart';
import '../logic/weather.dart';
import 'atomic_write.dart';

/// Où vit l'archive météo : un fichier sur le téléphone, ou la mémoire dans les tests.
abstract class WeatherStore {
  Future<({bool enabled, List<Reading> readings})> load();

  Future<void> save({required bool pEnabled, required List<Reading> pReadings});

  /// Range les dernières prévisions pour le service d'arrière-plan.
  Future<void> saveForecast(List<Reading> pForecast, DateTime pFetchedAt);
}

class MemoryWeatherStore implements WeatherStore {
  MemoryWeatherStore({this.enabled = false, List<Reading>? readings}) : readings = readings ?? [];

  bool enabled;
  List<Reading> readings;
  List<Reading> forecast = [];
  DateTime? forecastAt;

  @override
  Future<({bool enabled, List<Reading> readings})> load() async =>
      (enabled: enabled, readings: readings);

  @override
  Future<void> save({required bool pEnabled, required List<Reading> pReadings}) async {
    enabled = pEnabled;
    readings = pReadings;
  }

  @override
  Future<void> saveForecast(List<Reading> pForecast, DateTime pFetchedAt) async {
    forecast = pForecast;
    forecastAt = pFetchedAt;
  }
}

/// Fichier `meteo.json`, écrit sans risque de fichier à moitié écrit.
class FileWeatherStore implements WeatherStore {
  FileWeatherStore(this.file);

  final File file;

  @override
  Future<({bool enabled, List<Reading> readings})> load() async => await file.exists()
      ? parseWeatherFile(await file.readAsString())
      : (enabled: false, readings: <Reading>[]);

  @override
  Future<void> save({required bool pEnabled, required List<Reading> pReadings}) async {
    await writeAtomically(file, weatherJson(pEnabled: pEnabled, pReadings: pReadings));
  }

  @override
  Future<void> saveForecast(List<Reading> pForecast, DateTime pFetchedAt) async {
    final vFile = File('${file.parent.path}/previsions.json');
    await writeAtomically(vFile, forecastFileJson(pForecast, pFetchedAt));
  }
}
