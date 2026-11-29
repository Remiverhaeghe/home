import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/drying.dart';
import 'package:home/logic/reading.dart';

final _now = DateTime(2026, 12, 10, 9);
final _since = DateTime(2026, 12, 1, 14);

/// Huit relevés par jour (toutes les 3 h) du 1er au 9 décembre, à l'humidité donnée par jour.
List<Reading> _days(double Function(int pDay) pHumidity, {int from = 1, int to = 9}) => [
  for (var vDay = from; vDay <= to; vDay++)
    for (var vHour = 0; vHour < 24; vHour += 3)
      Reading(at: DateTime(2026, 12, vDay, vHour), temp: 18, humidity: pHumidity(vDay)),
];

void main() {
  group('humidité par jour', () {
    test('aujourd\'hui, les jours d\'avant le suivi et les jours trop pauvres sont écartés', () {
      final vReadings = [
        ..._days((pDay) => 60, from: 1, to: 3),
        Reading(at: DateTime(2026, 12, 4, 12), temp: 18, humidity: 90),
        Reading(at: DateTime(2026, 12, 10, 8), temp: 18, humidity: 99),
      ];

      final vMeans = dailyHumidity(vReadings, _since, _now);

      expect(vMeans, [60, 60, 60]);
    });
  });

  group('tendance', () {
    test('une humidité qui baisse de 2 points par jour : le séchage continue', () {
      final vResult = dryingTrend(_days((pDay) => 80 - 2.0 * pDay), _since, _now);

      expect(vResult.trend, DryingTrend.dropping);
      expect(vResult.perDay, closeTo(-2, 1e-9));
    });

    test('une humidité qui ne bouge plus : fini ou bloqué', () {
      final vResult = dryingTrend(_days((pDay) => pDay < 5 ? 70 - 4.0 * pDay : 52), _since, _now);

      expect(vResult.trend, DryingTrend.stable);
    });

    test('une humidité qui remonte de 2 points par jour', () {
      final vResult = dryingTrend(_days((pDay) => 40 + 2.0 * pDay), _since, _now);

      expect(vResult.trend, DryingTrend.rising);
      expect(vResult.perDay, closeTo(2, 1e-9));
    });

    test('moins de quatre jours complets : trop tôt', () {
      final vResult = dryingTrend(_days((pDay) => 60, from: 7, to: 9), DateTime(2026, 12, 7), _now);

      expect(vResult.trend, DryingTrend.tooEarly);
      expect(vResult.perDay, isNull);
    });

    test('la limite d\'un point par jour compte déjà comme une baisse', () {
      final vResult = dryingTrend(_days((pDay) => 70 - 1.0 * pDay), _since, _now);

      expect(vResult.trend, DryingTrend.dropping);
    });
  });

  group('sechage.json', () {
    test('l\'écriture puis la relecture redonnent les mêmes pièces et dates', () {
      final vWatched = {'Salon': DateTime(2026, 12, 1, 14), 'Chambre': DateTime(2026, 11, 20)};

      expect(parseDrying(dryingJson(vWatched)), vWatched);
    });

    test('un fichier abîmé, d\'une autre version ou à date illisible n\'ajoute rien', () {
      expect(parseDrying('pas du json'), isEmpty);
      expect(parseDrying('{"version":2,"rooms":{"A":"2026-12-01"}}'), isEmpty);
      expect(parseDrying('{"version":1,"rooms":{"A":"hier","B":"2026-12-01"}}'), {
        'B': DateTime(2026, 12, 1),
      });
    });
  });
}
