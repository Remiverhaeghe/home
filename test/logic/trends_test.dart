import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/house.dart';
import 'package:home/logic/reading.dart';
import 'package:home/logic/trends.dart';

Reading r(DateTime pAt, double pTemp, [double pHumidity = 50]) =>
    Reading(at: pAt, temp: pTemp, humidity: pHumidity);

/// Un relevé par pas, de [pFrom] (inclus) à [pTo] (exclu), à la température donnée par [pTemp].
List<Reading> series(
  DateTime pFrom,
  DateTime pTo,
  double Function(DateTime) pTemp, {
  Duration pStep = const Duration(hours: 1),
  double pHumidity = 50,
}) => [
  for (var vAt = pFrom; vAt.isBefore(pTo); vAt = vAt.add(pStep)) r(vAt, pTemp(vAt), pHumidity),
];

void main() {
  final vNow = DateTime(2026, 12, 15, 12);

  test('le mois en cours est comparé au même mois l\'an passé', () {
    final vReadings = [
      ...series(DateTime(2025, 12), DateTime(2026, 1), (_) => 19),
      ...series(DateTime(2026, 12), vNow, (_) => 20),
    ];

    final vResult = monthVsLastYear(vReadings, vNow)!;

    expect(vResult.thisMonth, 20);
    expect(vResult.lastYear, 19);
    expect(vResult.delta, 1);
  });

  test('sans relevés d\'il y a un an, pas de comparaison', () {
    expect(monthVsLastYear(series(DateTime(2026, 12), vNow, (_) => 20), vNow), isNull);
  });

  test('la grille moyenne les relevés par jour de semaine et par heure', () {
    // Le 7 décembre 2026 est un lundi
    final vGrid = weekdayHourGrid([
      r(DateTime(2026, 12, 7, 8, 5), 20),
      r(DateTime(2026, 12, 14, 8, 40), 22),
      r(DateTime(2026, 12, 13, 23), 17),
    ]);

    expect(vGrid[0][8], 21);
    expect(vGrid[6][23], 17);
    expect(vGrid[0][9], isNull);
    expect(vGrid, hasLength(7));
  });

  group('habitude d\'humidité', () {
    List<Reading> showers(int pDays) => [
      for (var vDay = 0; vDay < pDays; vDay++) ...[
        r(DateTime(2026, 12, 1 + vDay, 6, 40), 20, 50),
        r(DateTime(2026, 12, 1 + vDay, 7), 21, 72),
        r(DateTime(2026, 12, 1 + vDay, 12), 21, 50),
      ],
    ];

    test('une heure qui revient trois fois fait une habitude', () {
      final vHabit = humidityHabit(showers(4))!;

      expect(vHabit.hour, 7);
      expect(vHabit.count, 4);
    });

    test('deux épisodes seulement ne font pas une habitude', () {
      expect(humidityHabit(showers(2)), isNull);
    });
  });

  test('l\'inertie est le temps pour perdre un degré', () {
    final vReadings = series(
      DateTime(2026, 12, 14, 18),
      DateTime(2026, 12, 14, 22),
      (pAt) => 21 - pAt.difference(DateTime(2026, 12, 14, 18)).inMinutes / 60,
      pStep: const Duration(minutes: 30),
    );

    expect(inertiaPerDegree(vReadings)!.inMinutes, 60);
    expect(inertiaPerDegree([r(vNow, 20)]), isNull);
  });

  group('changement d\'habitude', () {
    List<Reading> twoWeeks(double pRecentNight) => series(
      vNow.subtract(const Duration(days: 27)),
      vNow,
      (pAt) => pAt.hour < 6 && pAt.isAfter(vNow.subtract(const Duration(days: 14)))
          ? pRecentNight
          : pAt.hour < 6
          ? 17
          : 20,
      pStep: const Duration(minutes: 30),
    );

    test('une nuit plus chaude de 2,5 °C d\'une quinzaine à l\'autre est signalée', () {
      final vChange = behaviourChange(twoWeeks(19.5), vNow)!;

      expect(vChange.part, DayPart.night);
      expect(vChange.delta, closeTo(2.5, 1e-9));
    });

    test('un écart sous 1,5 °C ne l\'est pas', () {
      expect(behaviourChange(twoWeeks(18), vNow), isNull);
    });
  });

  group('lecture des pièces', () {
    final vHouse = const House()
        .withPlace('A', const SensorPlace(room: 'Salon'))
        .withPlace('B', const SensorPlace(room: 'Cave'))
        .withPlace('Dehors', const SensorPlace(outdoor: true));
    final vFrom = vNow.subtract(const Duration(days: 2));

    Sensor sensor(String pName, double pTemp, double pHumidity) => Sensor(
      name: pName,
      readings: series(vFrom, vNow, (_) => pTemp, pHumidity: pHumidity),
    );

    test('le classement va de la pièce la plus confortable à la moins confortable', () {
      final vRanking = comfortRanking(
        [sensor('A', 20, 50), sensor('B', 15, 50), sensor('Dehors', 20, 50)],
        vHouse,
        vNow,
      );

      expect(vRanking.map((pR) => (pR.name, pR.share)), [('Salon', 1.0), ('Cave', 0.0)]);
    });

    test('trop peu de relevés : la pièce n\'est pas classée', () {
      expect(
        comfortRanking(
          [
            Sensor(
              name: 'A',
              readings: [r(vNow.subtract(const Duration(hours: 1)), 20), r(vNow, 20)],
            ),
          ],
          vHouse,
          vNow,
        ),
        isEmpty,
      );
    });

    test('le point de rosée donne la marge et le risque de buée', () {
      final vRooms = dewByRoom([sensor('A', 20, 55), sensor('B', 20, 90)], vHouse, vNow);

      expect(vRooms.first.name, 'Cave');
      expect(vRooms.first.risk, isTrue);
      expect(vRooms.last.risk, isFalse);
      expect(vRooms.last.margin, greaterThan(vRooms.first.margin));
    });

    test('une mesure de plus de deux heures ne compte pas pour le point de rosée', () {
      final vOld = Sensor(
        name: 'A',
        readings: [r(vNow.subtract(const Duration(hours: 3)), 20, 50)],
      );

      expect(dewByRoom([vOld], vHouse, vNow), isEmpty);
    });
  });

  test('les degrés-jours additionnent l\'écart à 18 °C des jours assez mesurés', () {
    final vOutdoor = [
      ...series(DateTime(2026, 12, 12), DateTime(2026, 12, 15), (_) => 8),
      // Un jour trop peu mesuré est écarté
      r(DateTime(2026, 12, 11, 10), 0),
    ];

    final vResult = degreeDays(vOutdoor, vNow)!;

    expect(vResult.value, 30);
    expect(vResult.days, 3);
    expect(degreeDays(const [], vNow), isNull);
  });

  test('un jour plus chaud que la base ne retire rien aux degrés-jours', () {
    final vOutdoor = [
      ...series(DateTime(2026, 12, 13), DateTime(2026, 12, 14), (_) => 25),
      ...series(DateTime(2026, 12, 14), DateTime(2026, 12, 15), (_) => 8),
    ];

    expect(degreeDays(vOutdoor, vNow)!.value, 10);
  });

  test('l\'effet d\'une note est donné pour chaque pièce où les relevés le permettent', () {
    // À minuit : la comparaison coupe les relevés au début du jour de la note
    final vDate = DateTime(vNow.year, vNow.month, vNow.day - 20);
    final vHouse = const House().withPlace('A', const SensorPlace(room: 'Salon'));
    Sensor around(String pName, double pBefore, double pAfter) => Sensor(
      name: pName,
      readings: series(
        vDate.subtract(const Duration(days: 14)),
        vDate.add(const Duration(days: 14)),
        (pAt) => pAt.isBefore(vDate) ? pBefore : pAfter,
      ),
    );

    final vEffects = noteEffects(
      vDate,
      [around('A', 18, 20), around('B', 19, 19), const Sensor(name: 'C')],
      vHouse,
      vNow,
    );

    expect(vEffects.map((pE) => pE.name), ['Salon', 'B']);
    expect(vEffects.first.effect.tempChange, closeTo(2, 1e-9));
  });
}
