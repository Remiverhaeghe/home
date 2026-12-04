/// Conseils du jour pour l'accueil : gel et chaleur annoncés aujourd'hui et demain, nuit plus froide
/// que d'habitude. Mêmes calculs que l'écran des prévisions ; les phrases sont écrites par l'écran,
/// qui les traduit.
library;

import 'forecast_advice.dart';
import 'reading.dart';

enum AdviceKind { frost, hot, preheat }

class DayAdvice {
  const DayAdvice({required this.kind, required this.today, this.value, this.minutes});

  final AdviceKind kind;

  /// Vrai pour aujourd'hui, faux pour demain.
  final bool today;

  /// Température prévue (gel, chaleur).
  final double? value;

  /// Minutes de chauffe en plus (nuit plus froide).
  final int? minutes;
}

/// Conseils d'aujourd'hui puis de demain ; vide sans prévision ou sans rien à signaler.
List<DayAdvice> dayAdvice({
  required List<Reading> pForecast,
  required List<Reading> pArchive,
  required DateTime pNow,
}) {
  if (pForecast.isEmpty) {
    return const [];
  }
  final vToday = DateTime(pNow.year, pNow.month, pNow.day);
  final rAdvice = <DayAdvice>[];
  for (final vFrost in frostAhead(pForecast, pNow, pDays: 2)) {
    rAdvice.add(
      DayAdvice(kind: AdviceKind.frost, today: vFrost.day == vToday, value: vFrost.value),
    );
  }
  for (final vHot in hotDaysAhead(pForecast, pNow, pDays: 2)) {
    rAdvice.add(DayAdvice(kind: AdviceKind.hot, today: vHot.day == vToday, value: vHot.value));
  }
  final vPreheat = preheatAdvice(pForecast: pForecast, pArchive: pArchive, pNow: pNow);
  if (vPreheat != null) {
    rAdvice.add(DayAdvice(kind: AdviceKind.preheat, today: false, minutes: vPreheat.extraMinutes));
  }
  rAdvice.sort((pA, pB) => (pB.today ? 1 : 0).compareTo(pA.today ? 1 : 0));

  return rAdvice;
}
