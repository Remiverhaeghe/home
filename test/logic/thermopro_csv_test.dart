import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/reading.dart';
import 'package:home/logic/readings_csv.dart';
import 'package:home/logic/thermopro_csv.dart';

const _header =
    '﻿Horodatage pour chaque échantillon de fréquence chaque 1 min\n'
    '﻿Date,Heure,Température_Celsius,Humidité_Relative(%)\n';

void main() {
  test('le nom vient du fichier, sans la date ni les tirets bas', () {
    expect(
      thermoproSensorName('TempProSensor_Export_chambre_parent_28112026.csv'),
      'Chambre parent',
    );
    expect(thermoproSensorName('/tmp/TempProSensor_Export_bureau_28112026.CSV'), 'Bureau');
    expect(thermoproSensorName('mesures_cave.csv'), 'Mesures cave');
    expect(thermoproSensorName('.csv'), 'ThermoPro');
  });

  test('un texte sans en-tête ThermoPro est refusé', () {
    expect(parseThermoproCsv('a,b,c\n1,2,3', 'x.csv'), isNull);
  });

  test('les lignes vides ou illisibles sont comptées et ignorées', () {
    final vCsv = parseThermoproCsv(
      '$_header'
          '﻿19/01/2025,10:31,17.7,35\r\n'
          '﻿19/01/2025,10:45,-,-\r\n'
          '﻿pas une ligne\r\n'
          '\r\n'
          '﻿19/01/2025,11:00,16.3,36\r\n',
      'TempProSensor_Export_bureau_28112026.csv',
    )!;

    expect(vCsv.sensorName, 'Bureau');
    expect(vCsv.skipped, 2);
    expect(vCsv.readings.map((pReading) => pReading.temp), [17.7, 16.3]);
    expect(vCsv.readings.first.at, DateTime(2025, 1, 19, 10, 31));
    expect(vCsv.readings.first.humidity, 35);
  });

  test('un relevé par tranche de dix minutes, trié par date', () {
    final vCsv = parseThermoproCsv(
      '${_header}19/01/2025,10:35,2,50\n'
          '19/01/2025,10:31,1,50\n'
          '19/01/2025,10:32,9,50\n'
          '19/01/2025,10:41,3,50\n',
      'x.csv',
    )!;

    expect(vCsv.readings.map((pReading) => pReading.temp), [1, 3]);

    final vAll = parseThermoproCsv(
      '${_header}19/01/2025,10:31,1,50\n19/01/2025,10:32,2,50\n',
      'x.csv',
      pStepMinutes: 1,
    )!;
    expect(vAll.readings, hasLength(2));
  });

  group('export de Home', () {
    const vText =
        'date;temperature_c;humidite_pct\n'
        '2026-11-28 17:36;17,3;40,0\n'
        '2026-11-28 17:43;17,2;41,0\n'
        'ligne abîmée\n'
        '2026-11-28 17:47;-;41,0\n';

    test('un export de Home se relit, avec le nom du capteur tiré du fichier', () {
      final vCsv = parseThermoproCsv(vText, 'home-TP357S-B5D0-.csv');

      expect(vCsv, isNotNull);
      expect(vCsv!.sensorName, 'TP357S-B5D0');
      expect(vCsv.readings.map((pR) => pR.temp), [17.3, 17.2]);
      expect(vCsv.readings.first.at, DateTime(2026, 11, 28, 17, 36));
      expect(vCsv.readings.first.humidity, 40);
      expect(vCsv.skipped, 2);
    });

    test('ce que Home exporte, Home le relit', () {
      final vReadings = [
        Reading(at: DateTime(2026, 12, 1, 8, 5), temp: 19.5, humidity: 55),
        Reading(at: DateTime(2026, 12, 1, 8, 15), temp: 20.1, humidity: 54),
      ];

      final vBack = parseHomeCsv(readingsCsv(vReadings), 'home-Salon.csv');

      expect(vBack!.sensorName, 'Salon');
      expect(vBack.readings.map((pR) => pR.at), vReadings.map((pR) => pR.at));
      expect(vBack.readings.map((pR) => pR.temp), [19.5, 20.1]);
    });

    test('un texte sans en-tête reste refusé', () {
      expect(parseThermoproCsv('a;b;c\n1;2;3', 'x.csv'), isNull);
    });
  });
}
