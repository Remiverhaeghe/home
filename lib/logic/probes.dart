/// Sondes de température du poêle et des climatisations : leur mesure sert de relevé de pièce, avec
/// la position choisie pour chacune. Elles ne mesurent que la température (pas d'humidité), d'où
/// un journal à part des capteurs thermo-hygromètres.
library;

import 'dart:convert';

/// Relevés gardés par sonde ; au-delà, les plus anciens partent.
const probeKeep = 2000;

/// Écart minimal entre deux relevés d'une même sonde.
const probeMinGap = Duration(minutes: 5);

/// Identifiant de la sonde d'une clim, par son adresse ; celle du poêle est [stoveProbeId].
String acProbeId(String pHost) => 'clim:$pHost';
const stoveProbeId = 'poele';

/// Identifiant de la sonde d'une clim du cloud Daikin, par la clé de l'unité (`appareil/unité`).
String onectaProbeId(String pKey) => 'onecta:$pKey';

class ProbeReading {
  const ProbeReading({required this.at, required this.temp, this.humidity});

  final DateTime at;
  final double temp;

  /// Humidité en %, seulement quand l'appareil la donne.
  final double? humidity;
}

class ProbeLog {
  const ProbeLog([this.series = const {}]);

  /// Relevés de chaque sonde, du plus ancien au plus récent.
  final Map<String, List<ProbeReading>> series;

  List<ProbeReading> of(String pId) => series[pId] ?? const [];

  ProbeReading? lastOf(String pId) => of(pId).isEmpty ? null : of(pId).last;

  /// Ajoute un relevé, sauf s'il suit de trop près le précédent de la même sonde.
  ProbeLog record(String pId, DateTime pAt, double pTemp, {double? pHumidity}) {
    final vReadings = of(pId);
    if (vReadings.isNotEmpty && pAt.difference(vReadings.last.at) < probeMinGap) {
      return this;
    }
    final vNext = [...vReadings, ProbeReading(at: pAt, temp: pTemp, humidity: pHumidity)];

    return ProbeLog({
      ...series,
      pId: vNext.length > probeKeep ? vNext.sublist(vNext.length - probeKeep) : vNext,
    });
  }
}

String probeLogJson(ProbeLog pLog) => jsonEncode({
  for (final vEntry in pLog.series.entries)
    vEntry.key: [
      for (final vReading in vEntry.value)
        [
          vReading.at.toIso8601String(),
          vReading.temp,
          if (vReading.humidity != null) vReading.humidity,
        ],
    ],
});

/// Relit le journal ; une entrée abîmée est ignorée, un fichier illisible donne un journal vide.
ProbeLog parseProbeLog(String pText) {
  final rSeries = <String, List<ProbeReading>>{};
  try {
    for (final vEntry in (jsonDecode(pText) as Map<String, dynamic>).entries) {
      final vReadings = <ProbeReading>[];
      for (final vItem in vEntry.value as List<dynamic>) {
        final vValid = vItem is List && vItem.length >= 2;
        final vAt = vValid ? DateTime.tryParse('${vItem[0]}') : null;
        final vTemp = vValid ? vItem[1] : null;
        final vHumidity = vValid && vItem.length > 2 ? vItem[2] : null;
        if (vAt != null && vTemp is num) {
          vReadings.add(
            ProbeReading(
              at: vAt,
              temp: vTemp.toDouble(),
              humidity: vHumidity is num ? vHumidity.toDouble() : null,
            ),
          );
        }
      }
      rSeries[vEntry.key] = vReadings;
    }
  } on Object {
    return ProbeLog(rSeries);
  }

  return ProbeLog(rSeries);
}

/// Nombre minimal de paires sonde / capteur pour estimer l'écart de la sonde d'une clim.
const probeOffsetMinPairs = 5;

/// Écart entre deux mesures prises à moins de ce délai pour les rapprocher.
const probeOffsetPairWindow = Duration(minutes: 30);

/// Écart habituel (médiane) de la sonde d'une clim au-dessus du capteur de sa pièce, en °C ; null
/// sans assez de mesures rapprochées. La sonde est près de l'unité, en hauteur, et lit plus chaud
/// que la pièce, surtout en chauffant : lue telle quelle, elle fait couper la clim trop tôt.
double? probeOffset(List<ProbeReading> pProbe, List<ProbeReading> pSensor) {
  final vDiffs = <double>[];
  for (final vReading in pProbe) {
    ProbeReading? vNearest;
    for (final vOther in pSensor) {
      final vGap = vOther.at.difference(vReading.at).abs();
      if (vGap <= probeOffsetPairWindow &&
          (vNearest == null || vGap < vNearest.at.difference(vReading.at).abs())) {
        vNearest = vOther;
      }
    }
    if (vNearest != null) {
      vDiffs.add(vReading.temp - vNearest.temp);
    }
  }
  if (vDiffs.length < probeOffsetMinPairs) {
    return null;
  }
  vDiffs.sort();
  final vMiddle = vDiffs.length ~/ 2;

  return vDiffs.length.isOdd ? vDiffs[vMiddle] : (vDiffs[vMiddle - 1] + vDiffs[vMiddle]) / 2;
}

/// Fraîcheur du dernier relevé d'une sonde.
enum ProbeFreshness { fresh, stale, silent, none }

/// Délai au-delà duquel une sonde est « à surveiller » puis « silencieuse ».
const probeStaleAfter = Duration(hours: 3);
const probeSilentAfter = Duration(hours: 12);

/// Fraîcheur d'une sonde à l'instant [pNow], d'après son dernier relevé [pLast] ; `none` sans relevé.
ProbeFreshness probeFreshness(ProbeReading? pLast, DateTime pNow) {
  if (pLast == null) {
    return ProbeFreshness.none;
  }
  final vAge = pNow.difference(pLast.at);
  if (vAge >= probeSilentAfter) {
    return ProbeFreshness.silent;
  }

  return vAge >= probeStaleAfter ? ProbeFreshness.stale : ProbeFreshness.fresh;
}
