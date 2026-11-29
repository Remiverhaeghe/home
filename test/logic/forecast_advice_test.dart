import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/energy_insights.dart';
import 'package:home/logic/forecast_advice.dart';
import 'package:home/logic/reading.dart';

final _now = DateTime(2026, 12, 10, 14);

/// Un relevé par heure du [pFrom] (inclus) au [pTo] (exclu), la température donnée par l'heure.
List<Reading> _hours(
  DateTime pFrom,
  DateTime pTo,
  double Function(DateTime pAt) pTemp, {
  double humidity = 70,
}) {
  final vList = <Reading>[];
  for (var vAt = pFrom; vAt.isBefore(pTo); vAt = vAt.add(const Duration(hours: 1))) {
    vList.add(Reading(at: vAt, temp: pTemp(vAt), humidity: humidity));
  }

  return vList;
}

/// Température qui suit le jour : 2 °C la nuit, 8 °C le jour, décalée de [pShift].
double Function(DateTime) _day(double pShift) =>
    (pAt) => (pAt.hour >= 22 || pAt.hour < 8 ? 2.0 : 8.0) + pShift;

void main() {
  group('chauffer plus tôt', () {
    final vArchive = _hours(DateTime(2026, 12, 2), DateTime(2026, 12, 10, 14), _day(0));

    test('une nuit prévue 5 °C plus froide : 50 minutes d\'avance', () {
      final vForecast = _hours(DateTime(2026, 12, 10, 14), DateTime(2026, 12, 13), _day(-5));

      final vAdvice = preheatAdvice(pForecast: vForecast, pArchive: vArchive, pNow: _now)!;

      expect(vAdvice.forecastMin, -3);
      expect(vAdvice.usualMin, 2);
      expect(vAdvice.gap, 5);
      expect(vAdvice.extraMinutes, 50);
    });

    test('l\'avance est bornée entre 15 et 60 minutes', () {
      final vSlight = _hours(DateTime(2026, 12, 10, 14), DateTime(2026, 12, 13), _day(-3));
      final vBig = _hours(DateTime(2026, 12, 10, 14), DateTime(2026, 12, 13), _day(-12));

      expect(preheatAdvice(pForecast: vSlight, pArchive: vArchive, pNow: _now)!.extraMinutes, 30);
      expect(preheatAdvice(pForecast: vBig, pArchive: vArchive, pNow: _now)!.extraMinutes, 60);
    });

    test('une nuit presque comme les autres : pas de conseil', () {
      final vForecast = _hours(DateTime(2026, 12, 10, 14), DateTime(2026, 12, 13), _day(-2));

      expect(preheatAdvice(pForecast: vForecast, pArchive: vArchive, pNow: _now), isNull);
    });

    test('sans trois nuits d\'archive ou sans prévision de la nuit : pas de conseil', () {
      final vForecast = _hours(DateTime(2026, 12, 10, 14), DateTime(2026, 12, 13), _day(-8));
      final vShort = _hours(DateTime(2026, 12, 8, 20), DateTime(2026, 12, 10, 14), _day(0));

      expect(preheatAdvice(pForecast: vForecast, pArchive: vShort, pNow: _now), isNull);
      expect(preheatAdvice(pForecast: const [], pArchive: vArchive, pNow: _now), isNull);
    });
  });

  group('gel et chaleur', () {
    test('les jours dont le minimum prévu est au gel sont listés, avec leur minimum', () {
      final vForecast = _hours(DateTime(2026, 12, 10, 14), DateTime(2026, 12, 13), (pAt) {
        return pAt.day == 11 ? -2 : 4;
      });

      final vDays = frostAhead(vForecast, _now);

      expect(vDays, hasLength(1));
      expect(vDays.single.day, DateTime(2026, 12, 11));
      expect(vDays.single.value, -2);
    });

    test(
      'pas de gel prévu : liste vide ; un jour hors de la fenêtre de trois jours est ignoré',
      () {
        final vForecast = _hours(DateTime(2026, 12, 10, 14), DateTime(2026, 12, 15), (pAt) {
          return pAt.day == 14 ? -4 : 3;
        });

        expect(frostAhead(vForecast, _now), isEmpty);
      },
    );

    test('une journée à 31 °C est annoncée chaude, 29 °C non', () {
      final vForecast = _hours(DateTime(2026, 7, 10, 14), DateTime(2026, 7, 13), (pAt) {
        return pAt.day == 11 ? 31 : 29;
      });

      final vDays = hotDaysAhead(vForecast, DateTime(2026, 7, 10, 14));

      expect(vDays.map((pDay) => pDay.day.day), [11]);
      expect(vDays.single.value, 31);
    });
  });

  group('bon moment pour aérer', () {
    final room = Reading(at: DateTime(2026, 12, 10, 13), temp: 20, humidity: 75);

    test('l\'heure la plus sèche de la journée, entre 8 h et 21 h', () {
      final vForecast = [
        ..._hours(DateTime(2026, 12, 10, 14), DateTime(2026, 12, 11, 24), (_) => 5, humidity: 90),
        Reading(at: DateTime(2026, 12, 11, 11), temp: 6, humidity: 50),
        Reading(at: DateTime(2026, 12, 11, 3), temp: 0, humidity: 20),
      ];

      final vWindow = bestAiringHour(vForecast, room, _now)!;

      expect(vWindow.at, DateTime(2026, 12, 11, 11));
      expect(vWindow.outside, lessThan(vWindow.inside));
    });

    test('si l\'air extérieur est aussi humide que la pièce, aérer ne sert à rien', () {
      final vForecast = _hours(
        DateTime(2026, 12, 10, 14),
        DateTime(2026, 12, 11, 14),
        (_) => 18,
        humidity: 90,
      );

      expect(bestAiringHour(vForecast, room, _now), isNull);
    });
  });

  group('rafraîchir la nuit', () {
    final hot = Reading(at: DateTime(2026, 12, 10, 13), temp: 27, humidity: 50);

    test('l\'heure la plus fraîche de la nuit, quand la pièce est chaude', () {
      final vForecast = [
        ..._hours(DateTime(2026, 12, 10, 14), DateTime(2026, 12, 11, 14), (_) => 20),
        Reading(at: DateTime(2026, 12, 11, 4), temp: 12, humidity: 50),
        Reading(at: DateTime(2026, 12, 10, 16), temp: 5, humidity: 50),
      ];

      final vWindow = bestCoolingHour(vForecast, hot, _now)!;

      expect(vWindow.at, DateTime(2026, 12, 11, 4));
      expect(vWindow.outside, 12);
      expect(vWindow.inside, 27);
    });

    test('une pièce sous 24 °C n\'a pas besoin d\'être rafraîchie', () {
      final vForecast = _hours(DateTime(2026, 12, 10, 14), DateTime(2026, 12, 11, 14), (_) => 5);

      expect(
        bestCoolingHour(vForecast, Reading(at: _now, temp: 23.9, humidity: 50), _now),
        isNull,
      );
    });

    test('sans écart de 3 °C avec l\'air extérieur, ouvrir ne sert à rien', () {
      final vForecast = _hours(DateTime(2026, 12, 10, 14), DateTime(2026, 12, 11, 14), (_) => 24.5);

      expect(bestCoolingHour(vForecast, hot, _now), isNull);
    });

    test('hors de la nuit ou au-delà de 24 h, rien n\'est retenu', () {
      final vForecast = [
        Reading(at: DateTime(2026, 12, 11, 12), temp: 0, humidity: 50),
        Reading(at: DateTime(2026, 12, 12, 3), temp: 0, humidity: 50),
        Reading(at: DateTime(2026, 12, 10, 2), temp: 0, humidity: 50),
      ];

      expect(bestCoolingHour(vForecast, hot, _now), isNull);
    });
  });

  group('poêle ou clim', () {
    const prices = FuelPrices(pellet: 0.09, electric: 0.25);

    test('par grand froid, la clim rend peu : le poêle gagne', () {
      final vResult = stoveOrAc(prices, -3)!;

      expect(vResult.choice, HeatChoice.stove);
      expect(vResult.cop, 2.3);
      expect(vResult.stoveCost, closeTo(0.09 / 0.9, 1e-9));
      expect(vResult.acCost, closeTo(0.25 / 2.3, 1e-9));
    });

    test('par temps doux, la clim rend 3,8 : elle gagne', () {
      final vResult = stoveOrAc(const FuelPrices(pellet: 0.12, electric: 0.2), 10)!;

      expect(vResult.choice, HeatChoice.ac);
      expect(vResult.cop, 3.8);
    });

    test('sans prix ou sans prévision : pas de comparaison', () {
      expect(stoveOrAc(null, 5), isNull);
      expect(stoveOrAc(prices, null), isNull);
    });

    test('le rendement de la clim baisse avec le froid', () {
      expect([-10.0, -5.0, 0.0, 2.0, 5.0, 7.0, 12.0].map(acCopAt), [
        1.8,
        1.8,
        2.3,
        2.3,
        3.0,
        3.0,
        3.8,
      ]);
    });

    test('la moyenne des prochaines 24 h demande six heures de prévision', () {
      final vForecast = _hours(DateTime(2026, 12, 10, 14), DateTime(2026, 12, 11, 14), (_) => 4);

      expect(nextDayMean(vForecast, _now), 4);
      expect(nextDayMean(vForecast.take(3).toList(), _now), isNull);
    });
  });

  group('fin de mois corrigée', () {
    // Du 1er au 9 décembre : 8 °C de moyenne, soit 10 degrés-jours par jour
    final vArchive = _hours(DateTime(2026, 12, 1), DateTime(2026, 12, 10), (_) => 8);

    test('un froid prévu deux fois plus fort double la dépense des jours restants', () {
      final vForecast = _hours(DateTime(2026, 12, 10), DateTime(2026, 12, 13), (_) => -2);

      final vResult = correctedMonthEnd(
        pSpent: 9,
        pDaysElapsed: 9.5,
        pDaysInMonth: 31,
        pArchive: vArchive,
        pForecast: vForecast,
        pNow: _now,
      )!;

      expect(vResult.factor, closeTo(2, 1e-9));
      expect(vResult.projected, closeTo(9 + 9 / 9.5 * 21.5 * 2, 1e-9));
    });

    test('un temps plus doux ramène la facture, mais pas sous 30 % du rythme', () {
      final vMild = _hours(DateTime(2026, 12, 10), DateTime(2026, 12, 13), (_) => 17.5);

      final vResult = correctedMonthEnd(
        pSpent: 9,
        pDaysElapsed: 9.5,
        pDaysInMonth: 31,
        pArchive: vArchive,
        pForecast: vMild,
        pNow: _now,
      )!;

      expect(vResult.factor, 0.3);
    });

    test('un mois sans froid mesurable ou sans assez de jours : pas de correction', () {
      final vWarm = _hours(DateTime(2026, 7, 1), DateTime(2026, 7, 10), (_) => 25);
      final vForecast = _hours(DateTime(2026, 12, 10), DateTime(2026, 12, 13), (_) => 0);

      expect(
        correctedMonthEnd(
          pSpent: 9,
          pDaysElapsed: 9.5,
          pDaysInMonth: 31,
          pArchive: vWarm,
          pForecast: vForecast,
          pNow: _now,
        ),
        isNull,
      );
      expect(
        correctedMonthEnd(
          pSpent: 9,
          pDaysElapsed: 9.5,
          pDaysInMonth: 31,
          pArchive: vArchive,
          pForecast: vForecast.take(24).toList(),
          pNow: _now,
        ),
        isNull,
      );
    });
  });
}
