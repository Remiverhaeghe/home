import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/house.dart';
import 'package:home/logic/outdoor_now.dart';

String _body({int pDays = 4}) => jsonEncode({
  'current': {
    'temperature_2m': 1.5,
    'relative_humidity_2m': 90,
    'apparent_temperature': -2.0,
    'is_day': 1,
    'weather_code': 73,
    'wind_speed_10m': 35.0,
    'wind_direction_10m': 300,
    'precipitation': 0.4,
    'snowfall': 0.6,
  },
  'daily': {
    'time': [
      '2026-12-05',
      '2026-12-06',
      '2026-12-07',
      '2026-12-08',
      '2026-12-09',
    ].take(pDays).toList(),
    'weather_code': [73, 61, 3, 0, 95].take(pDays).toList(),
    'temperature_2m_max': [2.0, 5.5, 7.0, 9.0, 11.0].take(pDays).toList(),
    'temperature_2m_min': [-3.0, 0.5, 2.0, 4.0, 6.0].take(pDays).toList(),
    'precipitation_sum': [3.0, 6.2, 0.0, 0.0, 12.0].take(pDays).toList(),
    'precipitation_probability_max': [90, 80, 10, 0, 100].take(pDays).toList(),
    'snowfall_sum': [4.5, 0.0, 0.0, 0.0, 0.0].take(pDays).toList(),
    'wind_speed_10m_max': [40.0, 55.0, 20.0, 10.0, 70.0].take(pDays).toList(),
  },
});

void main() {
  test('la demande ajoute la neige et trois jours à venir, avec les seules coordonnées', () {
    final vUri = conditionsUri(
      const HouseLocation(label: 'Maison', latitude: 48.8, longitude: 2.3),
    );

    expect(vUri.queryParameters['current'], contains('snowfall'));
    expect(vUri.queryParameters['daily'], contains('snowfall_sum'));
    expect(vUri.queryParameters['daily'], contains('weather_code'));
    expect(vUri.queryParameters['daily'], contains('wind_speed_10m_max'));
    expect(vUri.queryParameters['forecast_days'], '4');
    expect(vUri.queryParameters.length, 6);
  });

  test('aujourd\'hui : neige tombée et neige prévue', () {
    final vNow = parseConditions(_body())!;

    expect(vNow.sky, SkyKind.snow);
    expect(vNow.snowCm, 0.6);
    expect(vNow.snowSumCm, 4.5);
    expect(vNow.tempMin, -3);
    expect(vNow.tempMax, 2);
  });

  test('les jours à venir : ciel, extrêmes, pluie, neige et vent', () {
    final vDays = parseConditions(_body())!.days;

    expect(vDays, hasLength(3));
    expect(vDays.first.date, DateTime(2026, 12, 6));
    expect(vDays.first.sky, SkyKind.rain);
    expect(vDays.first.tempMax, 5.5);
    expect(vDays.first.tempMin, 0.5);
    expect(vDays.first.rainChance, 80);
    expect(vDays.first.rainMm, 6.2);
    expect(vDays.first.snowCm, 0);
    expect(vDays.first.windMaxKmh, 55);
    expect(vDays[1].sky, SkyKind.cloudy);
    expect(vDays[2].sky, SkyKind.clear);
  });

  test('un jour de plus que prévu n\'est pas gardé', () {
    expect(parseConditions(_body(pDays: 5))!.days, hasLength(forecastDaysAhead));
  });

  test('sans jours à venir ou sans champs, rien n\'est inventé', () {
    expect(parseConditions(_body(pDays: 1))!.days, isEmpty);
    final vOld = parseConditions(
      jsonEncode({
        'current': {'temperature_2m': 5, 'relative_humidity_2m': 50},
        'daily': {
          'time': ['2026-12-05', 'pas une date', '2026-12-07'],
        },
      }),
    )!;

    expect(vOld.snowCm, isNull);
    expect(vOld.snowSumCm, isNull);
    expect(vOld.days, hasLength(1));
    expect(vOld.days.single.sky, SkyKind.cloudy);
    expect(vOld.days.single.tempMax, isNull);
  });
}
