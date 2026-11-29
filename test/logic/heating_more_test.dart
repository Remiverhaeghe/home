import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/energy_insights.dart';
import 'package:home/logic/heating_more.dart';
import 'package:home/logic/pellet_runs.dart';
import 'package:home/logic/reading.dart';

final _now = DateTime(2026, 12, 15, 12);

Reading _at(DateTime pAt, double pTemp) => Reading(at: pAt, temp: pTemp, humidity: 50);

/// Une montée de 17 à 20 °C en [pMinutesPerStep] × 3, qui commence à [pStart].
List<Reading> _rise(DateTime pStart, int pMinutesPerStep) => [
  for (var vStep = 0; vStep < 4; vStep++)
    _at(pStart.add(Duration(minutes: vStep * pMinutesPerStep)), 17.0 + vStep),
];

void main() {
  test('un degré de plus coûte 7 % du mois, et un demi-degré la moitié', () {
    expect(setpointStepCost(100), closeTo(7, 1e-9));
    expect(setpointStepCost(100, pDegrees: 0.5), closeTo(3.5, 1e-9));
    expect(setpointStepCost(0), 0);
  });

  group('saisons', () {
    const vReport = SeasonReport(
      days: 60,
      truncated: false,
      climHours: 100,
      stoveHours: 40,
      cost: 80,
    );

    test('la clé est l\'année du 1er octobre', () {
      expect(seasonKey(DateTime(2026, 12, 15)), '2026');
      expect(seasonKey(DateTime(2027, 2, 1)), '2026');
      expect(seasonKey(DateTime(2026, 10, 1)), '2026');
    });

    test('la saison en cours est remplacée, sauf si elle couvrait déjà plus de jours', () {
      final vFirst = updatedSeasons({}, vReport, _now);
      expect(vFirst['2026']!.days, 60);

      const vShorter = SeasonReport(days: 30, truncated: false, climHours: 1, stoveHours: 1);
      expect(updatedSeasons(vFirst, vShorter, _now)['2026']!.days, 60);

      const vLonger = SeasonReport(days: 90, truncated: true, climHours: 200, stoveHours: 1);
      expect(updatedSeasons(vFirst, vLonger, _now)['2026']!.climHours, 200);
    });

    test('la paire donne la saison en cours et la précédente', () {
      final vSeasons = {
        '2025': const SeasonRecord(days: 90, climHours: 300, stoveHours: 100),
        '2026': const SeasonRecord(days: 60, climHours: 100, stoveHours: 40),
      };

      final vPair = seasonPair(vSeasons, _now);

      expect(vPair.current!.climHours, 100);
      expect(vPair.previous!.climHours, 300);
      expect(seasonPair({}, _now).previous, isNull);
    });

    test('le fichier se relit, objectif compris, et un fichier abîmé donne du vide', () {
      final vData = const SeasonData(goal: 400).withSeasons({
        '2025': const SeasonRecord(days: 90, climHours: 300.5, stoveHours: 100, cost: 120),
        '2026': const SeasonRecord(days: 10, climHours: 1, stoveHours: 0),
      });

      final vBack = parseSeasonData(seasonDataJson(vData));

      expect(vBack.goal, 400);
      expect(vBack.seasons['2025']!.cost, 120);
      expect(vBack.seasons['2026']!.cost, isNull);
      expect(parseSeasonData('pas du json').seasons, isEmpty);
      expect(parseSeasonData('[]').goal, isNull);
      expect(parseSeasonData('{"saisons": {"2025": {"jours": 1}, "2024": 3}}').seasons, isEmpty);
      expect(parseSeasonData('{"objectif": -5}').goal, isNull);
    });

    test('un objectif nul ou négatif est retiré', () {
      expect(const SeasonData(goal: 400).withGoal(0).goal, isNull);
      expect(const SeasonData().withGoal(250).goal, 250);
    });
  });

  group('montée en température', () {
    List<Reading> episodes(DateTime pFrom, int pMinutesPerStep, int pCount) => [
      for (var vIndex = 0; vIndex < pCount; vIndex++)
        ..._rise(pFrom.add(Duration(days: vIndex, hours: 0)), pMinutesPerStep),
    ];

    test('une montée deux fois plus lente est signalée', () {
      final vReadings = [
        ...episodes(_now.subtract(const Duration(days: 55)), 10, 4),
        ...episodes(_now.subtract(const Duration(days: 25)), 20, 4),
      ];

      final vRatio = heatingSlowdown(vReadings, _now);

      expect(vRatio, closeTo(2, 1e-9));
      expect(isSlowdownAlert(vRatio!), isTrue);
    });

    test('sans assez de montées d\'un côté, on ne dit rien', () {
      final vReadings = [
        ...episodes(_now.subtract(const Duration(days: 55)), 10, 2),
        ...episodes(_now.subtract(const Duration(days: 25)), 20, 4),
      ];

      expect(heatingSlowdown(vReadings, _now), isNull);
      expect(heatingSlowdown(const [], _now), isNull);
    });

    test('une montée aussi rapide n\'est pas une alerte', () {
      final vReadings = [
        ...episodes(_now.subtract(const Duration(days: 55)), 10, 4),
        ...episodes(_now.subtract(const Duration(days: 25)), 10, 4),
      ];

      expect(isSlowdownAlert(heatingSlowdown(vReadings, _now)!), isFalse);
    });
  });

  group('nuits', () {
    test('la moyenne ne compte que de 23 h à 6 h', () {
      final vReadings = [
        for (var vDay = 1; vDay <= 7; vDay++) ...[
          _at(DateTime(2026, 12, vDay, 23), 17),
          _at(DateTime(2026, 12, vDay, 0, 30), 17),
          _at(DateTime(2026, 12, vDay, 3), 16),
          _at(DateTime(2026, 12, vDay, 12), 22),
        ],
      ];

      expect(nightMean(vReadings, _now), closeTo(50 / 3, 1e-9));
    });

    test('trop peu de relevés de nuit : pas de moyenne', () {
      expect(nightMean([_at(DateTime(2026, 12, 14, 2), 17)], _now), isNull);
    });
  });

  group('fenêtres', () {
    test('une chute de 1,5 °C en dix minutes est une ouverture, comptée une fois', () {
      final vStart = DateTime(2026, 12, 10, 8);
      final vReadings = [
        _at(vStart, 20),
        _at(vStart.add(const Duration(minutes: 5)), 19.8),
        _at(vStart.add(const Duration(minutes: 10)), 18.0),
        _at(vStart.add(const Duration(minutes: 15)), 17.0),
        _at(vStart.add(const Duration(days: 1)), 20),
        _at(vStart.add(const Duration(days: 1, minutes: 5)), 20),
        _at(vStart.add(const Duration(days: 1, minutes: 10)), 18.2),
      ];

      expect(windowEpisodes(vReadings, _now), 2);
    });

    test('un refroidissement lent n\'est pas une ouverture', () {
      final vStart = DateTime(2026, 12, 10, 22);
      final vReadings = [
        for (var vStep = 0; vStep < 12; vStep++)
          _at(vStart.add(Duration(minutes: vStep * 10)), 20 - vStep * 0.2),
      ];

      expect(windowEpisodes(vReadings, _now), 0);
      expect(windowEpisodes(const [], _now), 0);
    });
  });

  group('poêle', () {
    test('la chaleur vient du débit donné, sinon rien', () {
      const vKey = '2026-12-14';
      final vRuns = const PelletRuns(minutesByDay: {vKey: 120}, kgPerHour: 1.5);

      expect(stoveHeatKwh(vRuns, 7, _now), closeTo(2 * 1.5 * pelletKwhPerKg, 1e-9));
      expect(stoveHeatKwh(const PelletRuns(minutesByDay: {vKey: 120}), 7, _now), isNull);
      expect(stoveHeatKwh(const PelletRuns(kgPerHour: 1.5), 7, _now), isNull);
    });

    test('le rendement d\'équilibre est le prix électrique sur celui des pellets', () {
      expect(breakEvenCop(const FuelPrices(pellet: 0.08, electric: 0.2)), closeTo(2.5, 1e-9));
      expect(breakEvenCop(null), isNull);
      expect(breakEvenCop(const FuelPrices(pellet: 0, electric: 0.2)), isNull);
    });
  });

  group('objectif de saison', () {
    test('la saison dure du 1er octobre au 30 avril', () {
      expect(seasonLengthDays(DateTime(2026, 12, 1)), 212);
      expect(seasonLengthDays(DateTime(2027, 2, 1)), 212);
      expect(seasonLengthDays(DateTime(2027, 11, 1)), 213);
    });

    test('le rythme projette la fin de saison, mais pas avant deux semaines', () {
      final vEarly = goalProgress(pSpent: 10, pGoal: 300, pDaysDone: 13, pSeasonDays: 212);
      final vLater = goalProgress(pSpent: 100, pGoal: 300, pDaysDone: 50, pSeasonDays: 200);

      expect(vEarly.projected, isNull);
      expect(vEarly.projectedOver, isFalse);
      expect(vLater.projected, 400);
      expect(vLater.projectedOver, isTrue);
      expect(vLater.exceeded, isFalse);
      expect(
        goalProgress(pSpent: 301, pGoal: 300, pDaysDone: 3, pSeasonDays: 200).exceeded,
        isTrue,
      );
    });
  });

  test('le CSV range les heures par jour puis par appareil', () {
    final vCsv = heatingCsv({
      'Salon': {'2026-12-02': 90, '2026-12-01': 60},
      'Poêle': {'2026-12-01': 30},
    });

    expect(
      vCsv,
      'date;appareil;heures_de_marche\n'
      '2026-12-01;Poêle;0,5\n'
      '2026-12-01;Salon;1,0\n'
      '2026-12-02;Salon;1,5\n',
    );
    expect(heatingCsv({}), 'date;appareil;heures_de_marche\n');
  });
}
