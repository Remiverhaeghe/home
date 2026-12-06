/// Conditions dehors à l'instant : ciel, ressenti, vent, pluie et extrêmes du jour, lus dans la
/// réponse du service météo, plus l'écart avec l'air de la maison. Un champ absent reste inconnu.
library;

import 'dart:convert';

import 'air_metrics.dart';
import 'house.dart';
import 'weather.dart';

/// Ciel regroupé en quelques familles, d'après les codes météo de l'OMM.
enum SkyKind { clear, partly, cloudy, fog, drizzle, rain, snow, thunder }

SkyKind skyOf(int pCode) {
  if (pCode == 0 || pCode == 1) {
    return SkyKind.clear;
  }
  if (pCode == 2) {
    return SkyKind.partly;
  }
  if (pCode == 3) {
    return SkyKind.cloudy;
  }
  if (pCode == 45 || pCode == 48) {
    return SkyKind.fog;
  }
  if (pCode >= 51 && pCode <= 57) {
    return SkyKind.drizzle;
  }
  if ((pCode >= 61 && pCode <= 67) || (pCode >= 80 && pCode <= 82)) {
    return SkyKind.rain;
  }
  if ((pCode >= 71 && pCode <= 77) || pCode == 85 || pCode == 86) {
    return SkyKind.snow;
  }
  if (pCode >= 95 && pCode <= 99) {
    return SkyKind.thunder;
  }

  return SkyKind.cloudy;
}

/// Une heure d'un jour à venir.
class HourForecast {
  const HourForecast({
    required this.at,
    required this.sky,
    this.temp,
    this.rainChance,
    this.rainMm,
    this.snowCm,
    this.windKmh,
    this.radiation,
  });

  final DateTime at;
  final SkyKind sky;
  final double? temp;
  final double? rainChance;
  final double? rainMm;
  final double? snowCm;
  final double? windKmh;

  /// Rayonnement solaire reçu à plat, en W/m² ; inconnu si le service ne l'a pas donné.
  final double? radiation;
}

/// Un jour à venir : ciel, extrêmes, pluie, neige et vent.
class DayForecast {
  const DayForecast({
    required this.date,
    required this.sky,
    this.tempMin,
    this.tempMax,
    this.rainChance,
    this.rainMm,
    this.snowCm,
    this.windMaxKmh,
    this.hours = const [],
  });

  final DateTime date;
  final SkyKind sky;
  final double? tempMin;
  final double? tempMax;

  /// Probabilité de précipitations du jour, en pourcents.
  final double? rainChance;
  final double? rainMm;

  /// Neige prévue, en centimètres.
  final double? snowCm;
  final double? windMaxKmh;

  /// Heure par heure, de minuit à 23 h ; vide si le service ne l'a pas donné.
  final List<HourForecast> hours;
}

/// Jours à venir gardés après aujourd'hui.
const forecastDaysAhead = 3;

/// Conditions du moment.
class OutdoorNow {
  const OutdoorNow({
    required this.sky,
    required this.isDay,
    required this.temp,
    required this.humidity,
    this.apparent,
    this.windKmh,
    this.windDegrees,
    this.rainMm,
    this.tempMin,
    this.tempMax,
    this.rainChance,
    this.rainSumMm,
    this.snowCm,
    this.snowSumCm,
    this.todayHours = const [],
    this.days = const [],
  });

  final SkyKind sky;
  final bool isDay;
  final double temp;
  final double humidity;

  /// Température ressentie.
  final double? apparent;
  final double? windKmh;

  /// D'où vient le vent, en degrés (0 = nord).
  final double? windDegrees;

  /// Pluie tombée dans l'heure.
  final double? rainMm;
  final double? tempMin;
  final double? tempMax;

  /// Probabilité de pluie du jour, en pourcents.
  final double? rainChance;

  /// Cumul de pluie prévu pour la journée.
  final double? rainSumMm;

  /// Neige tombée dans l'heure, en centimètres.
  final double? snowCm;

  /// Cumul de neige prévu pour la journée, en centimètres.
  final double? snowSumCm;

  /// Les heures d'aujourd'hui, de minuit à 23 h ; vide si le service ne les a pas données.
  final List<HourForecast> todayHours;

  /// Les jours suivants, du lendemain au plus à [forecastDaysAhead].
  final List<DayForecast> days;
}

/// Demande des conditions du moment : même serveur, mêmes coordonnées seules.
Uri conditionsUri(HouseLocation pLocation) => Uri(
  scheme: 'https',
  host: weatherHost,
  path: '/v1/forecast',
  queryParameters: {
    'latitude': pLocation.latitude.toStringAsFixed(4),
    'longitude': pLocation.longitude.toStringAsFixed(4),
    'current':
        'temperature_2m,relative_humidity_2m,apparent_temperature,is_day,weather_code,'
        'wind_speed_10m,wind_direction_10m,precipitation,snowfall',
    'daily':
        'weather_code,temperature_2m_max,temperature_2m_min,precipitation_sum,'
        'precipitation_probability_max,snowfall_sum,wind_speed_10m_max',
    'hourly':
        'temperature_2m,weather_code,precipitation_probability,precipitation,snowfall,'
        'wind_speed_10m,shortwave_radiation',
    'forecast_days': '${forecastDaysAhead + 1}',
    'timezone': 'auto',
  },
);

double? _number(Object? pValue) => pValue is num && pValue.isFinite ? pValue.toDouble() : null;

double? _first(Object? pList) => pList is List && pList.isNotEmpty ? _number(pList.first) : null;

double? _at(Object? pList, int pIndex) =>
    pList is List && pIndex < pList.length ? _number(pList[pIndex]) : null;

/// Les heures du jour [pDate] d'après les tableaux « hourly » ; vide sans tableau d'heures.
List<HourForecast> _hours(Map<String, dynamic> pHourly, DateTime pDate) {
  final vTimes = pHourly['time'];
  if (vTimes is! List) {
    return const [];
  }
  final rHours = <HourForecast>[];
  for (var vIndex = 0; vIndex < vTimes.length; vIndex++) {
    final vText = vTimes[vIndex];
    final vAt = vText is String ? DateTime.tryParse(vText) : null;
    if (vAt == null || vAt.year != pDate.year || vAt.month != pDate.month || vAt.day != pDate.day) {
      continue;
    }
    final vCode = _at(pHourly['weather_code'], vIndex);
    rHours.add(
      HourForecast(
        at: vAt,
        sky: vCode == null ? SkyKind.cloudy : skyOf(vCode.round()),
        temp: _at(pHourly['temperature_2m'], vIndex),
        rainChance: _at(pHourly['precipitation_probability'], vIndex),
        rainMm: _at(pHourly['precipitation'], vIndex),
        snowCm: _at(pHourly['snowfall'], vIndex),
        windKmh: _at(pHourly['wind_speed_10m'], vIndex),
        radiation: _at(pHourly['shortwave_radiation'], vIndex),
      ),
    );
  }

  return rHours;
}

/// Les jours après aujourd'hui, d'après les tableaux « daily » (et « hourly » pour les heures) ;
/// un jour sans date est ignoré.
List<DayForecast> _days(Map<String, dynamic> pDaily, Map<String, dynamic> pHourly) {
  final vDates = pDaily['time'];
  if (vDates is! List) {
    return const [];
  }
  final rDays = <DayForecast>[];
  for (var vIndex = 1; vIndex < vDates.length && rDays.length < forecastDaysAhead; vIndex++) {
    final vText = vDates[vIndex];
    final vDate = vText is String ? DateTime.tryParse(vText) : null;
    if (vDate == null) {
      continue;
    }
    final vCode = _at(pDaily['weather_code'], vIndex);
    rDays.add(
      DayForecast(
        date: vDate,
        sky: vCode == null ? SkyKind.cloudy : skyOf(vCode.round()),
        tempMin: _at(pDaily['temperature_2m_min'], vIndex),
        tempMax: _at(pDaily['temperature_2m_max'], vIndex),
        rainChance: _at(pDaily['precipitation_probability_max'], vIndex),
        rainMm: _at(pDaily['precipitation_sum'], vIndex),
        snowCm: _at(pDaily['snowfall_sum'], vIndex),
        windMaxKmh: _at(pDaily['wind_speed_10m_max'], vIndex),
        hours: _hours(pHourly, vDate),
      ),
    );
  }

  return rDays;
}

/// Conditions d'après la réponse ; null sans température ni humidité du moment.
OutdoorNow? parseConditions(String pBody) {
  final Object? vRoot;
  try {
    vRoot = jsonDecode(pBody);
  } on FormatException {
    return null;
  }
  if (vRoot is! Map<String, dynamic>) {
    return null;
  }
  final vCurrent = vRoot['current'];
  if (vCurrent is! Map<String, dynamic>) {
    return null;
  }
  final vTemp = _number(vCurrent['temperature_2m']);
  final vHumidity = _number(vCurrent['relative_humidity_2m']);
  if (vTemp == null || vHumidity == null) {
    return null;
  }
  final vDaily = vRoot['daily'];
  final vDay = vDaily is Map<String, dynamic> ? vDaily : const <String, dynamic>{};
  final vCode = _number(vCurrent['weather_code']);
  final vHourly = vRoot['hourly'];
  final vHourlyMap = vHourly is Map<String, dynamic> ? vHourly : const <String, dynamic>{};
  final vTodayText = vDay['time'] is List && (vDay['time'] as List).isNotEmpty
      ? (vDay['time'] as List).first
      : null;
  final vToday = vTodayText is String ? DateTime.tryParse(vTodayText) : null;

  return OutdoorNow(
    sky: vCode == null ? SkyKind.cloudy : skyOf(vCode.round()),
    isDay: vCurrent['is_day'] != 0,
    temp: vTemp,
    humidity: vHumidity,
    apparent: _number(vCurrent['apparent_temperature']),
    windKmh: _number(vCurrent['wind_speed_10m']),
    windDegrees: _number(vCurrent['wind_direction_10m']),
    rainMm: _number(vCurrent['precipitation']),
    tempMin: _first(vDay['temperature_2m_min']),
    tempMax: _first(vDay['temperature_2m_max']),
    rainChance: _first(vDay['precipitation_probability_max']),
    rainSumMm: _first(vDay['precipitation_sum']),
    snowCm: _number(vCurrent['snowfall']),
    snowSumCm: _first(vDay['snowfall_sum']),
    todayHours: vToday == null ? const [] : _hours(vHourlyMap, vToday),
    days: _days(vDay, vHourlyMap),
  );
}

/// Point cardinal d'où vient le vent (huit secteurs, en lettres françaises).
String compassPoint(double pDegrees) {
  const vPoints = ['N', 'NE', 'E', 'SE', 'S', 'SO', 'O', 'NO'];
  final vIndex = ((pDegrees % 360 + 360) % 360 / 45).round() % 8;

  return vPoints[vIndex];
}

/// Ce que l'air de dehors ferait à l'humidité de la maison si on aérait.
enum AirEffect { drier, similar, wetter }

/// Écart entre dehors et la moyenne des pièces.
class OutdoorGap {
  const OutdoorGap({required this.tempDelta, required this.effect});

  /// Dehors moins dedans, en °C.
  final double tempDelta;
  final AirEffect effect;
}

/// Un écart d'humidité absolue en dessous de ce seuil (g/m³) ne change rien à l'aération.
const airGapThreshold = 1.0;

/// Écart avec dedans ; l'effet se juge sur l'humidité absolue, seule comparable entre deux
/// températures.
OutdoorGap outdoorGap({
  required double pOutTemp,
  required double pOutHumidity,
  required double pInTemp,
  required double pInHumidity,
}) {
  final vDifference =
      absoluteHumidity(pOutTemp, pOutHumidity) - absoluteHumidity(pInTemp, pInHumidity);

  return OutdoorGap(
    tempDelta: pOutTemp - pInTemp,
    effect: vDifference <= -airGapThreshold
        ? AirEffect.drier
        : vDifference >= airGapThreshold
        ? AirEffect.wetter
        : AirEffect.similar,
  );
}
