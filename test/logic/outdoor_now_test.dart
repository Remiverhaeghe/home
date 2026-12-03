import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/house.dart';
import 'package:home/logic/outdoor_now.dart';

String _body({Map<String, Object?>? current, Map<String, Object?>? daily}) => jsonEncode({
  'current':
      current ??
      {
        'temperature_2m': 4.5,
        'relative_humidity_2m': 80,
        'apparent_temperature': 1.2,
        'is_day': 0,
        'weather_code': 61,
        'wind_speed_10m': 18.4,
        'wind_direction_10m': 225,
        'precipitation': 0.3,
      },
  'daily':
      daily ??
      {
        'temperature_2m_max': [8.1],
        'temperature_2m_min': [2.0],
        'precipitation_sum': [4.2],
        'precipitation_probability_max': [70],
      },
});

void main() {
  test('familles de ciel', () {
    expect(skyOf(0), SkyKind.clear);
    expect(skyOf(1), SkyKind.clear);
    expect(skyOf(2), SkyKind.partly);
    expect(skyOf(3), SkyKind.cloudy);
    expect(skyOf(45), SkyKind.fog);
    expect(skyOf(53), SkyKind.drizzle);
    expect(skyOf(63), SkyKind.rain);
    expect(skyOf(81), SkyKind.rain);
    expect(skyOf(73), SkyKind.snow);
    expect(skyOf(86), SkyKind.snow);
    expect(skyOf(95), SkyKind.thunder);
    expect(skyOf(1234), SkyKind.cloudy);
  });

  test('demande : seulement les coordonnées de la maison', () {
    final vUri = conditionsUri(
      const HouseLocation(label: 'Maison', latitude: 48.8, longitude: 2.3),
    );
    expect(vUri.host, 'api.open-meteo.com');
    expect(vUri.queryParameters.keys, containsAll(['latitude', 'longitude', 'current', 'daily']));
    expect(vUri.queryParameters.length, 6);
  });

  test('réponse complète', () {
    final vNow = parseConditions(_body())!;
    expect(vNow.sky, SkyKind.rain);
    expect(vNow.isDay, isFalse);
    expect(vNow.temp, 4.5);
    expect(vNow.humidity, 80);
    expect(vNow.apparent, 1.2);
    expect(vNow.windKmh, 18.4);
    expect(vNow.windDegrees, 225);
    expect(vNow.rainMm, 0.3);
    expect(vNow.tempMin, 2.0);
    expect(vNow.tempMax, 8.1);
    expect(vNow.rainChance, 70);
    expect(vNow.rainSumMm, 4.2);
  });

  test('champs absents : inconnus, pas inventés', () {
    final vNow = parseConditions(
      _body(current: {'temperature_2m': 10, 'relative_humidity_2m': 50}, daily: {}),
    )!;
    expect(vNow.apparent, isNull);
    expect(vNow.windKmh, isNull);
    expect(vNow.tempMax, isNull);
    expect(vNow.rainChance, isNull);
    expect(vNow.isDay, isTrue);
    expect(vNow.sky, SkyKind.cloudy);
  });

  test('réponses inutilisables', () {
    expect(parseConditions('pas du json'), isNull);
    expect(parseConditions('[]'), isNull);
    expect(parseConditions('{}'), isNull);
    expect(parseConditions(_body(current: {'temperature_2m': 10})), isNull);
    expect(
      parseConditions(
        jsonEncode({
          'current': {'temperature_2m': 1, 'relative_humidity_2m': 5},
          'daily': 3,
        }),
      ),
      isNotNull,
    );
  });

  test('points cardinaux', () {
    expect(compassPoint(0), 'N');
    expect(compassPoint(359), 'N');
    expect(compassPoint(45), 'NE');
    expect(compassPoint(90), 'E');
    expect(compassPoint(225), 'SO');
    expect(compassPoint(270), 'O');
    expect(compassPoint(-90), 'O');
  });

  group('écart avec dedans', () {
    test('air froid et sec : aérer assèche', () {
      final vGap = outdoorGap(pOutTemp: 3, pOutHumidity: 70, pInTemp: 20, pInHumidity: 55);
      expect(vGap.tempDelta, -17);
      expect(vGap.effect, AirEffect.drier);
    });

    test('air doux et chargé : aérer humidifie', () {
      final vGap = outdoorGap(pOutTemp: 18, pOutHumidity: 95, pInTemp: 19, pInHumidity: 40);
      expect(vGap.effect, AirEffect.wetter);
    });

    test('air proche', () {
      final vGap = outdoorGap(pOutTemp: 20, pOutHumidity: 50, pInTemp: 20, pInHumidity: 52);
      expect(vGap.effect, AirEffect.similar);
    });
  });
}
