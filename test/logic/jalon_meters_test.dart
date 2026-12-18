import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/jalon_meters.dart';

String _file(List<Map<String, Object?>> pMeters) =>
    jsonEncode({'format': 'jalon-compteurs', 'version': 1, 'source': 'jalon', 'meters': pMeters});

Map<String, Object?> _meter(String pKind, List<List<Object>> pReadings) => {
  'id': pKind,
  'kind': pKind,
  'readings': [
    for (final vReading in pReadings) {'date': vReading[0], 'value': vReading[1]},
  ],
};

void main() {
  group('lecture du fichier de Jalon', () {
    test('le compteur d\'électricité le mieux relevé est gardé, trié par date', () {
      final vPoints = parseJalonElectricity(
        _file([
          _meter('water', [
            ['2026-11-01', 10],
            ['2026-12-01', 20],
          ]),
          _meter('electricity', [
            ['2026-12-02', 1340],
            ['2026-10-28', 1000],
          ]),
          _meter('electricity', [
            ['2026-10-28', 5],
          ]),
        ]),
      )!;

      expect(vPoints.map((pPoint) => pPoint.value), [1000, 1340]);
      expect(vPoints.first.date, DateTime(2026, 10, 28));
    });

    test('un relevé illisible ou négatif est ignoré, sans électricité la liste est vide', () {
      final vPoints = parseJalonElectricity(
        _file([
          {
            'kind': 'electricity',
            'readings': [
              {'date': 'pas une date', 'value': 5},
              {'date': '2026-11-01', 'value': -3},
              {'date': '2026-11-02', 'value': 'x'},
              'bizarre',
              {'date': '2026-11-03', 'value': 10},
            ],
          },
          'pas un compteur',
          {'kind': 'electricity', 'readings': 3},
        ]),
      )!;

      expect(vPoints, hasLength(1));
      expect(parseJalonElectricity(_file([_meter('gas', [])])), isEmpty);
    });

    test('ce qui n\'est pas un export de compteurs de Jalon est refusé', () {
      expect(parseJalonElectricity('{'), isNull);
      expect(parseJalonElectricity('[]'), isNull);
      expect(parseJalonElectricity('{"format":"jalon-echeances"}'), isNull);
      expect(parseJalonElectricity('{"format":"jalon-compteurs"}'), isNull);
    });

    test('les relevés gardés s\'écrivent et se relisent', () {
      final vPoints = [
        MeterPoint(date: DateTime(2026, 11, 1), value: 100.5),
        MeterPoint(date: DateTime(2026, 12, 1), value: 400),
      ];
      final vBack = parseMeterPoints(meterPointsJson(vPoints));

      expect(vBack.map((pPoint) => pPoint.value), [100.5, 400]);
      expect(vBack.last.date, DateTime(2026, 12, 1));
      expect(parseMeterPoints('{'), isEmpty);
      expect(parseMeterPoints('[]'), isEmpty);
    });
  });

  group('consommation d\'un mois', () {
    MeterPoint at(int pMonth, int pDay, double pValue) =>
        MeterPoint(date: DateTime(2026, pMonth, pDay), value: pValue);

    test('une période à cheval est répartie au prorata de ses jours', () {
      // 35 jours, 350 kWh : 10 kWh par jour ; novembre en a 30
      final vKwh = kwhOfMonth([at(10, 28, 1000), at(12, 2, 1350)], 2026, 11);

      expect(vKwh, closeTo(300, 0.001));
    });

    test('plusieurs relevés dans le mois s\'additionnent', () {
      final vKwh = kwhOfMonth([at(10, 22, 900), at(11, 11, 1100), at(12, 6, 1400)], 2026, 11);

      // 22 octobre → 11 novembre : 20 jours, 200 kWh (10/jour), 10 jours en novembre = 100 ;
      // 11 novembre → 6 décembre : 25 jours, 300 kWh (12/jour), 20 jours en novembre = 240
      expect(vKwh, closeTo(340, 0.001));
    });

    test('un mois mal couvert ou un index qui baisse ne donne aucun chiffre', () {
      expect(kwhOfMonth([at(11, 5, 1000), at(12, 2, 1300)], 2026, 11), isNull);
      expect(kwhOfMonth([at(10, 28, 1000), at(11, 20, 1300)], 2026, 11), isNull);
      expect(kwhOfMonth([at(10, 28, 1000)], 2026, 11), isNull);
      expect(kwhOfMonth(const [], 2026, 11), isNull);
      expect(kwhOfMonth([at(10, 28, 1500), at(12, 2, 1000)], 2026, 11), isNull);
    });

    test('deux relevés le même jour et un mois hors des périodes sont ignorés', () {
      final vKwh = kwhOfMonth(
        [at(10, 28, 1000), at(10, 28, 1000), at(12, 2, 1350)],
        2026,
        11,
      );

      expect(vKwh, closeTo(300, 0.001));
      expect(kwhOfMonth([at(10, 1, 100), at(10, 20, 200), at(12, 2, 400)], 2026, 11), isNotNull);
    });
  });
}
