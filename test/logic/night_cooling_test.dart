import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/night_cooling.dart';
import 'package:home/logic/reading.dart';

final _now = DateTime(2026, 12, 10, 12);

/// Une nuit de 0 h à 6 h, un relevé toutes les 30 minutes, qui varie de [pPerHour] °C par heure.
List<Reading> _night(int pDay, double pPerHour, {double pStart = 20}) => [
  for (var vStep = 0; vStep <= 12; vStep++)
    Reading(
      at: DateTime(2026, 12, pDay).add(Duration(minutes: 30 * vStep)),
      temp: pStart + pPerHour * vStep / 2,
      humidity: 50,
    ),
];

void main() {
  test('la perte médiane de plusieurs nuits est donnée en °C par heure', () {
    final vReadings = [..._night(8, -0.2), ..._night(9, -0.2), ..._night(10, -0.2)];

    final vResult = nightCooling(vReadings, _now);

    expect(vResult, isNotNull);
    expect(vResult!.perHour, closeTo(0.2, 0.01));
    expect(vResult.nights, 3);
    expect(vResult.perDegree, isNull);
  });

  test('une nuit où la pièce a remonté est écartée', () {
    final vReadings = [..._night(8, -0.2), ..._night(9, 0.3), ..._night(10, -0.2)];

    expect(nightCooling(vReadings, _now)!.nights, 2);
  });

  test('une seule nuit ne suffit pas', () {
    expect(nightCooling(_night(10, -0.2), _now), isNull);
  });

  test('une nuit pas encore terminée ne compte pas', () {
    final vReadings = [..._night(9, -0.2), ..._night(10, -0.2)];

    expect(nightCooling(vReadings, DateTime(2026, 12, 10, 4)), isNull);
  });

  test('avec l\'extérieur, la perte est ramenée à un degré d\'écart', () {
    final vReadings = [..._night(8, -0.2), ..._night(9, -0.2)];

    final vResult = nightCooling(vReadings, _now, pOutdoor: (pAt) => 5);

    expect(vResult!.perDegree, closeTo(0.2 / 14, 0.003));
  });

  test('un écart trop faible avec l\'extérieur ne donne pas de perte par degré', () {
    final vReadings = [..._night(8, -0.2, pStart: 7), ..._night(9, -0.2, pStart: 7)];

    expect(nightCooling(vReadings, _now, pOutdoor: (pAt) => 5)!.perDegree, isNull);
  });
}
