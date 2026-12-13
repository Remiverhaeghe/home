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
typedef SignalSummary = ({int? medianRssi, SignalQuality? quality, int hoursSeen, int samples});

/// Médiane en dessous de laquelle un capteur est à la limite : la qualité « bonne » s'arrête à
/// -75 dBm, ceci laisse cinq décibels de marge.
const signalMarginalRssi = -70;

/// Nombre de jours, sur les sept gardés, où la médiane doit être à la limite pour conseiller un
/// déplacement ou un relais.
const signalRelayDays = 3;

/// Médiane de chacun des sept derniers jours (0 : les 24 dernières heures), null sans relevé.
List<int?> signalDailyMedians(List<SignalSample> pSamples, DateTime pNow) {
  final vDays = List<List<int>>.generate(7, (_) => []);
  for (final vSample in pSamples) {
    final vAge = pNow.difference(vSample.at);
    if (vAge.isNegative) {
      continue;
    }
    final vDay = vAge.inHours ~/ 24;
    if (vDay < 7) {
      vDays[vDay].add(vSample.rssi);
    }
  }

  return [
    for (final vDay in vDays)
      if (vDay.isEmpty) null else (vDay..sort())[vDay.length ~/ 2],
  ];
}

/// Vrai quand le signal est à la limite depuis [signalRelayDays] jours ou plus : un creux passager
/// ne compte pas, un mauvais emplacement oui.
bool signalNeedsRelay(List<SignalSample> pSamples, DateTime pNow) {
  final vMedians = signalDailyMedians(pSamples, pNow);

  return vMedians.where((pMedian) => pMedian != null && pMedian <= signalMarginalRssi).length >=
      signalRelayDays;
}

/// Ordre d'affichage : les plus faibles d'abord, ceux sans signal ensuite, à égalité par nom.
int compareSignal(({String name, int? rssi}) pA, ({String name, int? rssi}) pB) {
  if (pA.rssi == null || pB.rssi == null) {
    if (pA.rssi != pB.rssi) {
      return pA.rssi == null ? 1 : -1;
    }

    return pA.name.compareTo(pB.name);
  }

  return pA.rssi != pB.rssi ? pA.rssi! - pB.rssi! : pA.name.compareTo(pB.name);
}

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
  final vHours = {for (final vSample in vRecent) pNow.difference(vSample.at).inHours};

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
