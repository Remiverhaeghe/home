/// Conseils de demain pour le bilan du soir : gel, chaleur, nuit plus froide que d'habitude.
/// Même calculs que l'écran des prévisions, écrits en une phrase courte chacun.
library;

import 'forecast_advice.dart';
import 'reading.dart';
import 'units.dart';

/// Phrases pour demain, d'après les prévisions et l'archive météo ; vide sans rien à signaler ou
/// sans prévision.
List<String> tomorrowAdvice({
  required List<Reading> pForecast,
  required List<Reading> pArchive,
  required DateTime pNow,
  Units? pUnits,
}) {
  final vUnits = pUnits ?? Units();
  if (pForecast.isEmpty) {
    return const [];
  }
  final vTomorrow = DateTime(pNow.year, pNow.month, pNow.day + 1);
  bool isTomorrow(DayExtreme pExtreme) => pExtreme.day == vTomorrow;
  final rLines = <String>[];
  for (final vFrost in frostAhead(pForecast, pNow, pDays: 2).where(isTomorrow)) {
    rLines.add('gel annoncé (${vUnits.temp(vFrost.value)} au plus bas)');
  }
  for (final vHot in hotDaysAhead(pForecast, pNow, pDays: 2).where(isTomorrow)) {
    rLines.add('journée chaude annoncée (${vUnits.temp(vHot.value)})');
  }
  final vPreheat = preheatAdvice(pForecast: pForecast, pArchive: pArchive, pNow: pNow);
  if (vPreheat != null) {
    rLines.add('nuit plus froide que d\'habitude, chauffer ${vPreheat.extraMinutes} min plus tôt');
  }

  return rLines;
}
