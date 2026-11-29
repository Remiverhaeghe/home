/// Export CSV de l'appli ThermoPro (TempPro) : un capteur, un relevé par minute.
library;

import 'reading.dart';

/// Relevés lus dans un export, avec le nom tiré du fichier.
class ThermoproCsv {
  const ThermoproCsv({required this.sensorName, required this.readings, required this.skipped});

  /// Nom donné au capteur dans l'appli ThermoPro, repris du nom du fichier.
  final String sensorName;
  final List<Reading> readings;

  /// Lignes sans mesure (« - ») ou illisibles, ignorées.
  final int skipped;
}

/// Nom du capteur d'après le nom du fichier : `TempProSensor_Export_chambre_parent_28112026.csv`
/// donne « Chambre parent ».
String thermoproSensorName(String pFileName) {
  final vFile = pFileName.split(RegExp(r'[\\/]')).last;
  final vStem = vFile.replaceFirst(RegExp(r'\.csv$', caseSensitive: false), '');
  final vMatch = RegExp(r'^TempProSensor_Export_(.+?)(?:_\d{8})?$').firstMatch(vStem);
  final vName = (vMatch?.group(1) ?? vStem).replaceAll('_', ' ').trim();
  if (vName.isEmpty) {
    return 'ThermoPro';
  }

  return vName[0].toUpperCase() + vName.substring(1);
}

final _line = RegExp(r'^(\d{1,2})/(\d{1,2})/(\d{4}),(\d{1,2}):(\d{2}),([^,]*),([^,]*)$');

/// Lit un export. Garde un relevé par tranche de [pStepMinutes] minutes (le plus ancien), pour ne pas
/// alourdir le téléphone avec huit mois à la minute. Renvoie null si le texte n'est pas un export
/// ThermoPro.
ThermoproCsv? parseThermoproCsv(String pText, String pFileName, {int pStepMinutes = 10}) {
  final vLines = pText.replaceAll('﻿', '').split(RegExp(r'\r?\n'));
  final vHeader = vLines.indexWhere((pLine) => pLine.trim().startsWith('Date,Heure,'));
  if (vHeader < 0) {
    return parseHomeCsv(pText, pFileName);
  }
  final vByStep = <int, Reading>{};
  var vSkipped = 0;
  final vStepMs = pStepMinutes * Duration.millisecondsPerMinute;
  for (final vRaw in vLines.skip(vHeader + 1)) {
    final vText = vRaw.trim();
    if (vText.isEmpty) {
      continue;
    }
    final vMatch = _line.firstMatch(vText);
    final vTemp = double.tryParse(vMatch?.group(6) ?? '');
    final vHumidity = double.tryParse(vMatch?.group(7) ?? '');
    if (vMatch == null || vTemp == null || vHumidity == null) {
      vSkipped++;
      continue;
    }
    final vAt = DateTime(
      int.parse(vMatch.group(3)!),
      int.parse(vMatch.group(2)!),
      int.parse(vMatch.group(1)!),
      int.parse(vMatch.group(4)!),
      int.parse(vMatch.group(5)!),
    );
    final vReading = Reading(at: vAt, temp: vTemp, humidity: vHumidity);
    vByStep.update(
      vAt.millisecondsSinceEpoch ~/ vStepMs,
      (pOld) => vAt.isBefore(pOld.at) ? vReading : pOld,
      ifAbsent: () => vReading,
    );
  }
  final vReadings = vByStep.values.toList()..sort((pA, pB) => pA.at.compareTo(pB.at));

  return ThermoproCsv(
    sensorName: thermoproSensorName(pFileName),
    readings: vReadings,
    skipped: vSkipped,
  );
}

/// Nom du capteur d'après un fichier exporté par Home : `home-TP357S-B5D0-.csv` donne
/// « TP357S-B5D0 ».
String homeSensorName(String pFileName) {
  final vFile = pFileName.split(RegExp(r'[\\/]')).last;
  final vStem = vFile.replaceFirst(RegExp(r'\.csv$', caseSensitive: false), '');
  final vName = vStem
      .replaceFirst(RegExp(r'^home-', caseSensitive: false), '')
      .replaceAll(RegExp(r'^-+|-+$'), '')
      .trim();

  return vName.isEmpty ? 'Capteur' : vName;
}

final _homeLine = RegExp(r'^(\d{4})-(\d{2})-(\d{2}) (\d{2}):(\d{2});([^;]*);([^;]*)$');

double? _homeNumber(String? pText) => double.tryParse((pText ?? '').trim().replaceAll(',', '.'));

/// Lit un export fait par Home (`date;temperature_c;humidite_pct`, virgule décimale), pour remettre
/// dans un capteur des relevés exportés plus tôt. Renvoie null si le texte n'en est pas un.
ThermoproCsv? parseHomeCsv(String pText, String pFileName) {
  final vLines = pText.replaceAll('\uFEFF', '').split(RegExp(r'\r?\n'));
  final vHeader = vLines.indexWhere((pLine) => pLine.trim().startsWith('date;temperature_c;'));
  if (vHeader < 0) {
    return null;
  }
  final rReadings = <Reading>[];
  var vSkipped = 0;
  for (final vRaw in vLines.skip(vHeader + 1)) {
    final vText = vRaw.trim();
    if (vText.isEmpty) {
      continue;
    }
    final vMatch = _homeLine.firstMatch(vText);
    final vTemp = _homeNumber(vMatch?.group(6));
    final vHumidity = _homeNumber(vMatch?.group(7));
    if (vMatch == null || vTemp == null || vHumidity == null) {
      vSkipped++;
      continue;
    }
    rReadings.add(
      Reading(
        at: DateTime(
          int.parse(vMatch.group(1)!),
          int.parse(vMatch.group(2)!),
          int.parse(vMatch.group(3)!),
          int.parse(vMatch.group(4)!),
          int.parse(vMatch.group(5)!),
        ),
        temp: vTemp,
        humidity: vHumidity,
      ),
    );
  }
  rReadings.sort((pA, pB) => pA.at.compareTo(pB.at));

  return ThermoproCsv(
    sensorName: homeSensorName(pFileName),
    readings: rReadings,
    skipped: vSkipped,
  );
}
