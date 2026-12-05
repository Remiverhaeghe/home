import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/boost.dart';
import 'package:home/logic/ready_goal.dart';
import 'package:home/logic/reading.dart';

const _host = '192.168.1.20';

// Lundi 7 décembre 2026.
DateTime _at(int pDay, int pHour, [int pMinute = 0]) => DateTime(2026, 12, pDay, pHour, pMinute);

/// De 16 à 21 °C en 100 minutes (3 °C/h), un relevé toutes les 5 minutes.
List<Reading> _climb(DateTime pAt) => [
  for (var vStep = 0; vStep <= 20; vStep++)
    Reading(
      at: pAt.add(Duration(minutes: 5 * vStep)),
      temp: 16 + 0.25 * vStep,
      humidity: 50,
    ),
];

List<Reading> _readings() => [
  ..._climb(_at(3, 5)),
  ..._climb(_at(4, 5)),
  Reading(at: _at(7, 5), temp: 17, humidity: 50),
];

ReadyGoal _goal({Set<int> weekdays = const {1, 2, 3, 4, 5}, String? date, double temp = 20}) =>
    ReadyGoal(
      id: 1,
      host: _host,
      temp: temp,
      minute: 7 * 60,
      weekdays: date == null ? weekdays : const {},
      date: date,
    );

List<Boost> _at7(DateTime pNow, ReadyGoal pGoal, List<Reading> pReadings) =>
    goalBoosts(pGoals: [pGoal], pReadingsOf: (_) => pReadings, pNow: pNow);

void main() {
  group('goalLead', () {
    test('utilise les montées mesurées de la pièce', () {
      // 3 °C à gagner à 3 °C/h : une heure
      final vLead = goalLead(_goal(), _readings());
      expect(vLead.measured, isTrue);
      expect(vLead.lead, const Duration(minutes: 60));
      expect(vLead.runs, 2);
    });

    test('sans montée mesurée, l\'avance par défaut', () {
      final vLead = goalLead(_goal(), const []);
      expect(vLead.measured, isFalse);
      expect(vLead.lead, goalFallbackLead);
    });
  });

  group('goalBoosts', () {
    test('rien avant l\'heure de départ, un coup de chaud ensuite', () {
      expect(_at7(_at(7, 5, 30), _goal(), _readings()), isEmpty);
      final vBoosts = _at7(_at(7, 6, 10), _goal(), _readings());
      expect(vBoosts, hasLength(1));
      expect(vBoosts.first.kind, BoostKind.goal);
      expect(vBoosts.first.temp, 20);
      expect(vBoosts.first.from, _at(7, 6));
      expect(vBoosts.first.until, _at(7, 8));
    });

    test('le maintien finit une heure après l\'heure voulue', () {
      expect(_at7(_at(7, 7, 59), _goal(), _readings()), hasLength(1));
      expect(_at7(_at(7, 8), _goal(), _readings()), isEmpty);
    });

    test('un objectif de semaine ne part pas le week-end', () {
      // Samedi 5 décembre : mêmes relevés, aucun coup de chaud
      expect(_at7(_at(5, 6, 30), _goal(), _readings()), isEmpty);
    });

    test('un objectif du lendemain part la veille si l\'avance passe minuit', () {
      const vGoal = ReadyGoal(
        id: 2,
        host: _host,
        temp: 20,
        minute: 30,
        weekdays: const {1, 2, 3, 4, 5, 6, 7},
      );
      final vBoosts = _at7(_at(7, 23, 45), vGoal, const []);
      expect(vBoosts, hasLength(1));
      expect(vBoosts.first.until, _at(8, 1, 30));
    });

    test('un objectif ponctuel ne vaut que pour son jour', () {
      final vGoal = _goal(date: '2026-12-07');
      expect(_at7(_at(7, 6, 30), vGoal, _readings()), hasLength(1));
      expect(_at7(_at(8, 6, 30), vGoal, _readings()), isEmpty);
      expect(vGoal.isOver(_at(7, 9)), isTrue);
      expect(vGoal.isOver(_at(7, 6)), isFalse);
    });
  });

  group('JSON', () {
    test('aller-retour', () {
      final vGoals = [
        _goal(),
        ReadyGoal(id: 2, host: _host, temp: 24, minute: 1140, date: '2026-12-08'),
      ];
      final vBack = parseGoals(goalsToJson(vGoals));
      expect(vBack, hasLength(2));
      expect(vBack.first.weekdays, {1, 2, 3, 4, 5});
      expect(vBack.last.date, '2026-12-08');
      expect(vBack.last.minute, 1140);
    });

    test('une entrée abîmée est ignorée', () {
      expect(parseGoals('pas du json'), isEmpty);
      expect(parseGoals('[{"id":1,"host":"a","temp":20,"minute":9999,"weekdays":[1]}]'), isEmpty);
      expect(parseGoals('[{"id":1,"host":"a","temp":20,"minute":60}]'), isEmpty);
    });
  });
}
