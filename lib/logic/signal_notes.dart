/// Force du signal Bluetooth de chaque capteur, relevée à chaque annonce vue. Elle dit si un capteur
/// est trop loin du téléphone, ce qui explique la plupart des capteurs « muets ». Rangée dans
/// `signal.json`, partagée entre l'appli et le service d'arrière-plan.
library;

import 'dart:convert';

/// Un relevé de force du signal (RSSI, en dBm : plus proche de 0, meilleur).
typedef SignalSample = ({DateTime at, int rssi});

/// Écart minimal entre deux relevés gardés d'un même capteur.
const signalMinGap = Duration(minutes: 10);

/// Durée de garde des relevés.
const signalKeepFor = Duration(days: 7);

/// Plafond de relevés par capteur.
const signalMaxSamples = 1000;

/// Qualité de réception, d'après la médiane des relevés.
enum SignalQuality { good, fair, weak }

/// Résumé d'un capteur sur les dernières 24 h.
typedef SignalSummary = ({
  int? medianRssi,
  SignalQuality? quality,
  int hoursSeen,
  int samples,
});

/// Ajoute un relevé : ignoré s'il suit de trop près le précédent, les plus anciens sont retirés.
List<SignalSample> addSignalSample(List<SignalSample> pSamples, SignalSample pNew) {
  if (pSamples.isNotEmpty && pNew.at.difference(pSamples.last.at) < signalMinGap) {
    return pSamples;
  }
  final vLimit = pNew.at.subtract(signalKeepFor);
  final rSamples = [
    for (final vSample in pSamples)
      if (vSample.at.isAfter(vLimit)) vSample,
    pNew,
  ];

  return rSamples.length > signalMaxSamples
      ? rSamples.sublist(rSamples.length - signalMaxSamples)
      : rSamples;
}

/// Médiane, qualité et nombre d'heures où le capteur a été vu sur les 24 dernières heures.
SignalSummary summarizeSignal(List<SignalSample> pSamples, DateTime pNow) {
  final vSince = pNow.subtract(const Duration(hours: 24));
  final vRecent = [
    for (final vSample in pSamples)
      if (vSample.at.isAfter(vSince) && !vSample.at.isAfter(pNow)) vSample,
  ];
  if (vRecent.isEmpty) {
    return (medianRssi: null, quality: null, hoursSeen: 0, samples: 0);
  }
  final vSorted = [for (final vSample in vRecent) vSample.rssi]..sort();
  final vMedian = vSorted[vSorted.length ~/ 2];
  final vHours = {
    for (final vSample in vRecent) pNow.difference(vSample.at).inHours,
  };

  return (
    medianRssi: vMedian,
    quality: vMedian >= -75
        ? SignalQuality.good
        : vMedian >= -88
        ? SignalQuality.fair
        : SignalQuality.weak,
    hoursSeen: vHours.length,
    samples: vRecent.length,
  );
}

String signalNotesJson(Map<String, List<SignalSample>> pNotes) => jsonEncode({
  for (final vEntry in pNotes.entries)
    vEntry.key: [
      for (final vSample in vEntry.value) [vSample.at.toIso8601String(), vSample.rssi],
    ],
});

/// Relit le fichier ; un fichier abîmé ou une entrée inconnue donne moins de relevés, jamais une erreur.
Map<String, List<SignalSample>> parseSignalNotes(String pText) {
  final Object? vRoot;
  try {
    vRoot = jsonDecode(pText);
  } on FormatException {
    return {};
  }
  if (vRoot is! Map<String, dynamic>) {
    return {};
  }
  final rNotes = <String, List<SignalSample>>{};
  for (final vEntry in vRoot.entries) {
    final vRaw = vEntry.value;
    if (vRaw is! List<dynamic>) {
      continue;
    }
    final vSamples = <SignalSample>[];
    for (final vItem in vRaw) {
      if (vItem is List<dynamic> && vItem.length == 2) {
        final vAt = DateTime.tryParse('${vItem[0]}');
        final vRssi = vItem[1];
        if (vAt != null && vRssi is int) {
          vSamples.add((at: vAt, rssi: vRssi));
        }
      }
    }
    rNotes[vEntry.key] = vSamples;
  }

  return rNotes;
}
