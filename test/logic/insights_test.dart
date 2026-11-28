import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/heating_costs.dart';
import 'package:home/logic/insights.dart';
import 'package:home/logic/reading.dart';

Reading at(DateTime pAt, double pTemp, [double pHumidity = 50]) =>
    Reading(at: pAt, temp: pTemp, humidity: pHumidity);

void main() {
  final vNow = DateTime(2026, 12, 7, 12);

  group('périodes comparées', () {
    test('semaine, mois et année, chacun avec la période d\'avant', () {
      final vReadings = [
        at(vNow.subtract(const Duration(days: 10)), 18),
        at(vNow.subtract(const Duration(days: 3)), 21),
      ];

      final vChanges = periodChanges(vReadings, vNow);

      expect(vChanges.map((pC) => pC.days), [7, 30, 365]);
      expect(vChanges[0].temp, 21);
      expect(vChanges[0].previousTemp, 18);
      expect(vChanges[0].delta, 3);
      expect(vChanges[1].temp, 19.5);
      expect(vChanges[1].previousTemp, isNull);
      expect(vChanges[1].delta, isNull);
    });

    test('sans relevé, rien n\'est comparé', () {
      expect(periodChanges(const [], vNow).every((pC) => pC.temp == null), isTrue);
    });
  });

  group('temps de chauffe', () {
    test('mesure le temps pour gagner 3 °C', () {
      final vStart = DateTime(2026, 12, 7, 6);
      final vReadings = [
        for (var vStep = 0; vStep <= 6; vStep++)
          at(vStart.add(Duration(minutes: vStep * 10)), 16 + vStep * 0.6),
      ];

      final vTime = heatingTime(vReadings)!;

      expect(vTime.count, 1);
      expect(vTime.median, const Duration(minutes: 50));
    });

    test('un trou dans les relevés interrompt la montée', () {
      final vStart = DateTime(2026, 12, 7, 6);
      final vReadings = [
        at(vStart, 16),
        at(vStart.add(const Duration(minutes: 10)), 17),
        at(vStart.add(const Duration(hours: 5)), 19.5),
      ];

      expect(heatingTime(vReadings), isNull);
    });

    test('une baisse repart d\'un nouveau point bas', () {
      final vStart = DateTime(2026, 12, 7, 6);
      final vReadings = [
        at(vStart, 18),
        at(vStart.add(const Duration(minutes: 10)), 16),
        at(vStart.add(const Duration(minutes: 20)), 17.5),
        at(vStart.add(const Duration(minutes: 30)), 19.5),
      ];

      expect(heatingTime(vReadings)!.median, const Duration(minutes: 20));
    });

    test('sans montée complète, rien à dire', () {
      expect(heatingTime([at(vNow, 20), at(vNow.add(const Duration(minutes: 10)), 20.5)]), isNull);
    });
  });

  group('refroidissement', () {
    test('baisse moyenne en °C par heure', () {
      final vStart = DateTime(2026, 12, 7, 23);
      final vReadings = [
        for (var vStep = 0; vStep <= 6; vStep++)
          at(vStart.add(Duration(minutes: vStep * 10)), 20 - vStep * 0.25),
      ];

      expect(coolingRate(vReadings), closeTo(1.5, 0.001));
    });

    test('une baisse trop courte ne compte pas', () {
      final vReadings = [at(vNow, 20), at(vNow.add(const Duration(minutes: 10)), 19.5)];

      expect(coolingRate(vReadings), isNull);
    });

    test('une pièce qui ne fait que chauffer n\'a pas de vitesse', () {
      final vReadings = [
        for (var vStep = 0; vStep < 8; vStep++)
          at(vNow.add(Duration(minutes: vStep * 10)), 18 + vStep * 0.3),
      ];

      expect(coolingRate(vReadings), isNull);
    });
  });

  group('heures extrêmes', () {
    test('sans relevé, null', () {
      expect(extremeHours(const []), isNull);
    });

    test('heure la plus froide et heure la plus humide', () {
      final vDay = DateTime(2026, 12, 6);
      final vReadings = [
        at(vDay.add(const Duration(hours: 5)), 16, 55),
        at(vDay.add(const Duration(hours: 5, days: 1)), 15, 57),
        at(vDay.add(const Duration(hours: 14)), 21, 45),
        at(vDay.add(const Duration(hours: 22)), 19, 70),
      ];

      final vExtreme = extremeHours(vReadings)!;

      expect(vExtreme.coldestHour, 5);
      expect(vExtreme.coldestTemp, 15.5);
      expect(vExtreme.dampestHour, 22);
      expect(vExtreme.dampestHumidity, 70);
    });
  });

  group('chauffage', () {
    test('un degré de moins la nuit : le tiers d\'un degré tenu toute la journée', () {
      expect(nightDegreeSaving(300), closeTo(degreeSaving(300) / 3, 0.0001));
      expect(nightDegreeSaving(300, pNightHours: 12), closeTo(degreeSaving(300) / 2, 0.0001));
    });

    test('part du poêle dans la dépense', () {
      expect(stoveShare(30, 10), 0.75);
      expect(stoveShare(null, 10), isNull);
      expect(stoveShare(10, null), isNull);
      expect(stoveShare(0, 0), isNull);
    });
  });

  test('classement des pièces par vitesse de refroidissement', () {
    final vStart = DateTime(2026, 12, 7, 23);
    List<Reading> falling(double pStep) => [
      for (var vIndex = 0; vIndex <= 6; vIndex++)
        at(vStart.add(Duration(minutes: vIndex * 10)), 20 - vIndex * pStep),
    ];

    final vRanking = coolingRanking({
      'Salon': falling(0.1),
      'Chambre': falling(0.4),
      'Bureau': [at(vStart, 20)],
    });

    expect(vRanking.map((pRoom) => pRoom.room), ['Chambre', 'Salon']);
    expect(vRanking.first.rate, closeTo(2.4, 0.001));
  });
}
