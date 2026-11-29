/// Trous de relevé : les moments où un capteur n'a rien envoyé, jour par jour sur un mois, avec
/// la cause probable quand le journal détaillé en parle.
library;

import 'journal_filter.dart';
import 'reading.dart';

/// Au-delà de cet écart entre deux relevés, le capteur est considéré muet.
const readingGapMin = Duration(minutes: 30);

/// Un trou : de la dernière mesure avant la panne à la première après.
class ReadingGap {
  const ReadingGap({required this.start, required this.end});

  final DateTime start;
  final DateTime end;

  Duration get length => end.difference(start);
}

/// Trous de plus de [pMin] entre deux relevés consécutifs (les relevés sont rangés par date),
/// du plus long au plus court.
List<ReadingGap> readingGaps(List<Reading> pReadings, {Duration pMin = readingGapMin}) {
  final rGaps = <ReadingGap>[];
  for (var vIndex = 1; vIndex < pReadings.length; vIndex++) {
    final vBefore = pReadings[vIndex - 1].at;
    final vAfter = pReadings[vIndex].at;
    if (vAfter.difference(vBefore) > pMin) {
      rGaps.add(ReadingGap(start: vBefore, end: vAfter));
    }
  }
  rGaps.sort((pA, pB) => pB.length.compareTo(pA.length));

  return rGaps;
}

/// Part d'un jour couverte par des relevés : [fraction] va de 0 à 1.
class DayCoverage {
  const DayCoverage({required this.day, required this.fraction});

  final DateTime day;
  final double fraction;
}

/// Couverture des [pDays] derniers jours, du plus ancien à aujourd'hui. Un intervalle entre deux
/// relevés compte comme couvert s'il ne dépasse pas [pMax] ; l'intervalle entre le dernier relevé
/// et [pNow] compte de même. Les jours d'avant le premier relevé sont écartés, et aujourd'hui ne
/// compte que les heures déjà écoulées.
List<DayCoverage> dailyCoverage(
  List<Reading> pReadings,
  DateTime pNow, {
  int pDays = 30,
  Duration pMax = readingGapMin,
}) {
  if (pReadings.isEmpty) {
    return const [];
  }
  final vToday = DateTime(pNow.year, pNow.month, pNow.day);
  final vFirstDay = DateTime(
    pReadings.first.at.year,
    pReadings.first.at.month,
    pReadings.first.at.day,
  );
  final vCovered = <DateTime, int>{};
  void cover(DateTime pFrom, DateTime pTo) {
    var vFrom = pFrom;
    while (vFrom.isBefore(pTo)) {
      final vDay = DateTime(vFrom.year, vFrom.month, vFrom.day);
      final vNext = DateTime(vDay.year, vDay.month, vDay.day + 1);
      final vUntil = pTo.isBefore(vNext) ? pTo : vNext;
      vCovered[vDay] = (vCovered[vDay] ?? 0) + vUntil.difference(vFrom).inSeconds;
      vFrom = vUntil;
    }
  }

  for (var vIndex = 1; vIndex < pReadings.length; vIndex++) {
    final vBefore = pReadings[vIndex - 1].at;
    final vAfter = pReadings[vIndex].at;
    if (vAfter.difference(vBefore) <= pMax) {
      cover(vBefore, vAfter);
    }
  }
  final vLast = pReadings.last.at;
  if (!pNow.isBefore(vLast) && pNow.difference(vLast) <= pMax) {
    cover(vLast, pNow);
  }

  final rDays = <DayCoverage>[];
  for (var vBack = pDays - 1; vBack >= 0; vBack--) {
    final vDay = DateTime(vToday.year, vToday.month, vToday.day - vBack);
    if (vDay.isBefore(vFirstDay)) {
      continue;
    }
    final vEnd = vBack == 0 ? pNow : DateTime(vDay.year, vDay.month, vDay.day + 1);
    final vSeconds = vEnd.difference(vDay).inSeconds;
    final vShare = vSeconds <= 0 ? 0.0 : (vCovered[vDay] ?? 0) / vSeconds;
    rDays.add(DayCoverage(day: vDay, fraction: vShare.clamp(0.0, 1.0).toDouble()));
  }

  return rDays;
}

/// Mots du journal qui expliquent un trou.
const _causeWords = ['arrêté', 'ignoré', 'refus', 'permission', 'bluetooth', 'délai', 'impossible'];

/// Première ligne du journal qui dit pourquoi le capteur s'est tu : de cinq minutes avant le
/// début du trou à sa fin. Null quand le journal n'en parle pas (il ne garde que quelques heures).
String? probableCause(List<JournalEntry> pJournal, ReadingGap pGap) {
  final vFrom = pGap.start.subtract(const Duration(minutes: 5));
  for (final vEntry in pJournal) {
    if (vEntry.at.isBefore(vFrom) || vEntry.at.isAfter(pGap.end)) {
      continue;
    }
    final vMessage = vEntry.message.toLowerCase();
    if (_causeWords.any(vMessage.contains)) {
      return vEntry.message;
    }
  }

  return null;
}

/// Segments d'une courbe qui franchissent un trou : l'indice `i` désigne le segment qui va du
/// point `i - 1` au point `i`. Un segment est un trou quand son écart dépasse [pFactor] fois
/// l'écart habituel (la médiane) et au moins [pFloor] ; la courbe le trace alors en pointillés.
Set<int> gapSegments(
  List<DateTime> pTimes, {
  int pFactor = 6,
  Duration pFloor = const Duration(minutes: 30),
}) {
  if (pTimes.length < 3) {
    return const {};
  }
  final vSteps = [
    for (var vIndex = 1; vIndex < pTimes.length; vIndex++)
      pTimes[vIndex].difference(pTimes[vIndex - 1]).inSeconds,
  ];
  final vSorted = [...vSteps]..sort();
  final vLimit = vSorted[vSorted.length ~/ 2] * pFactor;
  final vThreshold = vLimit > pFloor.inSeconds ? vLimit : pFloor.inSeconds;

  return {
    for (var vIndex = 0; vIndex < vSteps.length; vIndex++)
      if (vSteps[vIndex] > vThreshold) vIndex + 1,
  };
}
