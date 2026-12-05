/// Avertissements sur demain d'après les prévisions : gel et neige annoncés la veille, pour
/// protéger ce qui est dehors et prévoir le chauffage.
library;

import 'outdoor_now.dart';

/// Minimale à partir de laquelle le gel est annoncé, en °C.
const frostWarnAt = 0.0;

/// Neige prévue pour la journée à partir de laquelle elle est annoncée, en centimètres.
const snowWarnFrom = 0.5;

enum ForecastWarningKind { frost, snow }

class ForecastWarning {
  const ForecastWarning({required this.kind, required this.date, required this.value});

  final ForecastWarningKind kind;
  final DateTime date;

  /// Température minimale (gel) ou neige prévue en centimètres (neige).
  final double value;
}

/// Gel puis neige annoncés pour le premier jour à venir ; rien s'il n'y a pas de prévision.
List<ForecastWarning> forecastWarnings(List<DayForecast> pDays) {
  if (pDays.isEmpty) {
    return const [];
  }
  final vTomorrow = pDays.first;
  final vMin = vTomorrow.tempMin;
  final vSnow = vTomorrow.snowCm ?? 0;

  return [
    if (vMin != null && vMin <= frostWarnAt)
      ForecastWarning(kind: ForecastWarningKind.frost, date: vTomorrow.date, value: vMin),
    if (vSnow >= snowWarnFrom)
      ForecastWarning(kind: ForecastWarningKind.snow, date: vTomorrow.date, value: vSnow),
  ];
}
