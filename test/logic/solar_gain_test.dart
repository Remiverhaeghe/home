import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/house.dart';
import 'package:home/logic/outdoor_now.dart';
import 'package:home/logic/solar_gain.dart';

void main() {
  final vNow = DateTime(2026, 6, 10, 10, 20);

  /// Une heure par valeur, à partir de 10 h le 10 juin.
  List<HourForecast> hours(List<double?> pRadiation) => [
    for (var vIndex = 0; vIndex < pRadiation.length; vIndex++)
      HourForecast(
        at: DateTime(2026, 6, 10, 10 + vIndex),
        sky: SkyKind.clear,
        radiation: pRadiation[vIndex],
      ),
  ];

  group('sunGainAdvice', () {
    test('le chauffage tourne et le soleil va suffire : baisser', () {
      final vAdvice = sunGainAdvice(
        pHours: hours([600, 700, 700, 500]),
        pNow: vNow,
        pRoomTemp: 21.5,
        pHeating: true,
      )!;

      expect(vAdvice.action, SunAction.lowerHeating);
      expect(vAdvice.expectedRise, closeTo(3.0, 1e-9));
    });

    test('rien ne chauffe, la pièce est fraîche : ne rien allumer', () {
      final vAdvice = sunGainAdvice(
        pHours: hours([400, 500, 500, 400]),
        pNow: vNow,
        pRoomTemp: 19,
        pHeating: false,
      )!;

      expect(vAdvice.action, SunAction.keepOff);
      expect(vAdvice.peakRadiation, 500);
      expect(vAdvice.peakAt, DateTime(2026, 6, 10, 11));
      expect(vAdvice.until, DateTime(2026, 6, 10, 14));
    });

    test('la pièce va dépasser 24 °C : se protéger', () {
      final vAdvice = sunGainAdvice(
        pHours: hours([800, 900, 900, 800]),
        pNow: vNow,
        pRoomTemp: 22,
        pHeating: false,
      )!;

      expect(vAdvice.action, SunAction.shade);
    });

    test('ciel couvert ou gain trop petit : aucun conseil', () {
      expect(
        sunGainAdvice(
          pHours: hours([80, 100, 90, 60]),
          pNow: vNow,
          pRoomTemp: 21,
          pHeating: true,
        ),
        isNull,
      );
      expect(
        sunGainAdvice(
          pHours: hours([150, 0, 0, 0]),
          pNow: vNow,
          pRoomTemp: 21,
          pHeating: true,
        ),
        isNull,
      );
    });

    test('rayonnement inconnu : aucun conseil', () {
      expect(
        sunGainAdvice(
          pHours: hours([null, null, null, null]),
          pNow: vNow,
          pRoomTemp: 21,
          pHeating: true,
        ),
        isNull,
      );
      expect(sunGainAdvice(pHours: [], pNow: vNow, pRoomTemp: 21, pHeating: true), isNull);
    });

    test('seules les quatre heures à venir comptent', () {
      final vAdvice = sunGainAdvice(
        pHours: [
          HourForecast(at: DateTime(2026, 6, 10, 9), sky: SkyKind.clear, radiation: 900),
          ...hours([300, 300, 300, 300, 900]),
        ],
        pNow: vNow,
        pRoomTemp: 19,
        pHeating: false,
      )!;

      expect(vAdvice.peakRadiation, 300);
      expect(vAdvice.expectedRise, closeTo(1.44, 1e-9));
    });

    test('le gain est plafonné', () {
      final vAdvice = sunGainAdvice(
        pHours: hours([1000, 1000, 1000, 1000]),
        pNow: vNow,
        pRoomTemp: 18,
        pHeating: false,
        pGain: 2,
      )!;

      expect(vAdvice.expectedRise, sunRiseMax);
    });

    test('pièce déjà chaude sans chauffage ni risque : aucun conseil', () {
      expect(
        sunGainAdvice(
          pHours: hours([300, 300, 300, 300]),
          pNow: vNow,
          pRoomTemp: 22.5,
          pHeating: false,
        ),
        isNull,
      );
    });
  });

  group('lecture du rayonnement', () {
    String body() => jsonEncode({
      'current': {'temperature_2m': 4.0, 'relative_humidity_2m': 70},
      'daily': {
        'time': ['2026-12-06', '2026-12-07'],
        'temperature_2m_max': [8.0, 9.0],
        'temperature_2m_min': [2.0, 3.0],
      },
      'hourly': {
        'time': ['2026-12-06T12:00', '2026-12-06T13:00', '2026-12-07T12:00'],
        'weather_code': [0, 3, 1],
        'shortwave_radiation': [310.5, null, 420],
      },
    });

    test('les heures d’aujourd’hui portent leur rayonnement', () {
      final vNow = parseConditions(body())!;

      expect(vNow.todayHours.map((pHour) => pHour.at.hour), [12, 13]);
      expect(vNow.todayHours.first.radiation, 310.5);
      expect(vNow.todayHours.last.radiation, isNull);
    });

    test('les heures de demain aussi', () {
      final vNow = parseConditions(body())!;

      expect(vNow.days.single.hours.single.radiation, 420);
    });

    test('la demande réclame le rayonnement', () {
      final vUri = conditionsUri(
        const HouseLocation(label: 'Maison', latitude: 48.8, longitude: 2.3),
      );

      expect(vUri.queryParameters['hourly'], contains('shortwave_radiation'));
    });
  });
}
