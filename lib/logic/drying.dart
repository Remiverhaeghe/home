/// Séchage d'une chape ou d'un enduit, suivi par l'humidité de l'air de la pièce : tant qu'elle
/// baisse, le chantier sèche ; quand elle se stabilise, il a fini ou il est bloqué. L'air n'est pas
/// le matériau : seul un hygromètre à pointes ou à bougie dit si la chape est prête.
library;

import 'dart:convert';

import 'reading.dart';

enum DryingTrend { tooEarly, dropping, stable, rising }

/// Jours complets avec assez de relevés avant de donner une tendance.
const dryingMinDays = 4;

/// Relevés minimum pour compter un jour.
const dryingMinPerDay = 6;

/// Variation d'humidité, en points par jour, au-delà de laquelle l'air monte ou baisse.
const dryingSlope = 1.0;

/// Moyennes d'humidité par jour complet depuis [pSince] (aujourd'hui exclu), dans l'ordre.
List<double> dailyHumidity(List<Reading> pReadings, DateTime pSince, DateTime pNow) {
  final vFirst = DateTime(pSince.year, pSince.month, pSince.day);
  final vToday = DateTime(pNow.year, pNow.month, pNow.day);
  final vSums = <DateTime, List<double>>{};
  for (final vReading in pReadings) {
    final vDay = DateTime(vReading.at.year, vReading.at.month, vReading.at.day);
    if (vDay.isBefore(vFirst) || !vDay.isBefore(vToday)) {
      continue;
    }
    final vList = vSums.putIfAbsent(vDay, () => [0, 0]);
    vList[0] += vReading.humidity;
    vList[1] += 1;
  }
  final vDays = vSums.keys.where((pDay) => vSums[pDay]![1] >= dryingMinPerDay).toList()..sort();

  return [for (final vDay in vDays) vSums[vDay]![0] / vSums[vDay]![1]];
}

/// Tendance de l'humidité sur les trois derniers jours complets du suivi, et variation moyenne par
/// jour (null quand il est trop tôt).
({DryingTrend trend, double? perDay}) dryingTrend(
  List<Reading> pReadings,
  DateTime pSince,
  DateTime pNow,
) {
  final vMeans = dailyHumidity(pReadings, pSince, pNow);
  if (vMeans.length < dryingMinDays) {
    return (trend: DryingTrend.tooEarly, perDay: null);
  }
  final vLast = vMeans.sublist(vMeans.length - 3);
  final vPerDay = (vLast.last - vLast.first) / 2;
  final vTrend = vPerDay <= -dryingSlope
      ? DryingTrend.dropping
      : vPerDay >= dryingSlope
      ? DryingTrend.rising
      : DryingTrend.stable;

  return (trend: vTrend, perDay: vPerDay);
}

/// Fichier `sechage.json`, version 1 : pièce suivie et date de début du suivi.
String dryingJson(Map<String, DateTime> pWatched) => jsonEncode({
  'version': 1,
  'rooms': {for (final vEntry in pWatched.entries) vEntry.key: vEntry.value.toIso8601String()},
});

/// Relit le fichier ; un fichier abîmé ou une date illisible n'ajoutent rien.
Map<String, DateTime> parseDrying(String pText) {
  final Object? vRoot;
  try {
    vRoot = jsonDecode(pText);
  } on FormatException {
    return {};
  }
  if (vRoot is! Map<String, dynamic> || vRoot['version'] != 1 || vRoot['rooms'] is! Map) {
    return {};
  }
  final rWatched = <String, DateTime>{};
  for (final vEntry in (vRoot['rooms'] as Map).entries) {
    final vAt = vEntry.value is String ? DateTime.tryParse(vEntry.value as String) : null;
    if (vEntry.key is String && vAt != null) {
      rWatched[vEntry.key as String] = vAt;
    }
  }

  return rWatched;
}
