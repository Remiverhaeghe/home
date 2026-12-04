import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/reading.dart';
import 'package:home/logic/why_cold.dart';

final _now = DateTime(2026, 12, 7, 12);

Reading _at(Duration pAgo, double pTemp) =>
    Reading(at: _now.subtract(pAgo), temp: pTemp, humidity: 50);

List<Reading> _steady(double pTemp) => [
  for (var vMinutes = 120; vMinutes >= 0; vMinutes -= 10) _at(Duration(minutes: vMinutes), pTemp),
];

void main() {
  group('pourquoi il fait froid', () {
    test('une pièce assez chaude n\'a rien à expliquer', () {
      expect(whyCold(pReadings: _steady(21), pNow: _now), isEmpty);
    });

    test('sans relevé ou avec un relevé trop ancien, rien n\'est deviné', () {
      expect(whyCold(pReadings: const [], pNow: _now), isEmpty);
      final vOld = [_at(const Duration(hours: 3), 15)];
      expect(whyCold(pReadings: vOld, pNow: _now), isEmpty);
    });

    test('une chute encore en cours désigne la fenêtre ouverte', () {
      final vReadings = [
        for (var vMinutes = 120; vMinutes >= 0; vMinutes -= 10)
          _at(Duration(minutes: vMinutes), vMinutes > 55 ? 20.5 : 18),
      ];
      final vFound = whyCold(pReadings: vReadings, pNow: _now);
      expect(vFound.map((pFound) => pFound.cause), contains(ColdCause.windowOpen));
      expect(vFound.first.value, greaterThanOrEqualTo(1.5));
    });

    test('un dehors proche de la pièce explique le froid', () {
      final vFound = whyCold(
        pReadings: _steady(17),
        pNow: _now,
        pOutdoor: [_at(Duration.zero, 12)],
      );
      expect(vFound.single.cause, ColdCause.outdoorCold);
      expect(vFound.single.value, 12);
    });

    test('un dehors doux ou ancien n\'est pas retenu', () {
      expect(
        whyCold(pReadings: _steady(17), pNow: _now, pOutdoor: [_at(Duration.zero, 2)]),
        isEmpty,
      );
      expect(
        whyCold(pReadings: _steady(17), pNow: _now, pOutdoor: [_at(const Duration(hours: 5), 14)]),
        isEmpty,
      );
    });

    test('une pièce qui perd sa chaleur 1,5 fois plus vite que la maison est signalée', () {
      final vReadings = [
        for (var vMinutes = 180; vMinutes >= 0; vMinutes -= 30)
          _at(Duration(minutes: vMinutes), 18.6 + vMinutes / 60 * 0.9),
      ];
      final vFast = whyCold(pReadings: vReadings, pNow: _now, pHouseRate: 0.3);
      expect(vFast.map((pFound) => pFound.cause), contains(ColdCause.coolsFast));
      final vNormal = whyCold(pReadings: vReadings, pNow: _now, pHouseRate: 0.8);
      expect(vNormal.map((pFound) => pFound.cause), isNot(contains(ColdCause.coolsFast)));
    });

    test('un seuil de froid réglé plus haut change le verdict', () {
      expect(
        whyCold(
          pReadings: _steady(20),
          pNow: _now,
          pColdBelow: 21,
          pOutdoor: [_at(Duration.zero, 15)],
        ),
        isNotEmpty,
      );
    });
  });
}
