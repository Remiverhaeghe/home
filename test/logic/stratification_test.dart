import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/reading.dart';
import 'package:home/logic/stratification.dart';

void main() {
  final vNow = DateTime(2026, 12, 6, 12);

  Reading at(double pTemp, {int pMinutesAgo = 5}) => Reading(
    at: vNow.subtract(Duration(minutes: pMinutesAgo)),
    temp: pTemp,
    humidity: 50,
  );

  Stratification? run(Reading? pHigh, Reading? pLow, {double pHighM = 4.0, double pLowM = 0.5}) =>
      stratification(pHigh: pHigh, pHighM: pHighM, pLow: pLow, pLowM: pLowM, pNow: vNow);

  test('air plus chaud en hauteur : écart, par mètre et niveau', () {
    final vResult = run(at(25), at(21))!;

    expect(vResult.gap, 4);
    expect(vResult.perMetre, closeTo(4 / 3.5, 1e-9));
    expect(vResult.level, StratLevel.strongAbove);
    expect(vResult.highTemp, 25);
    expect(vResult.lowTemp, 21);
  });

  test('niveaux : égal, plus chaud, franchement plus chaud', () {
    expect(run(at(21.9), at(21))!.level, StratLevel.even);
    expect(run(at(23), at(21))!.level, StratLevel.warmAbove);
    expect(run(at(24.9), at(21))!.level, StratLevel.warmAbove);
    expect(run(at(25), at(21))!.level, StratLevel.strongAbove);
  });

  test('bas plus chaud que le haut : écart négatif, niveau égal', () {
    final vResult = run(at(20), at(22))!;

    expect(vResult.gap, -2);
    expect(vResult.level, StratLevel.even);
  });

  test('un capteur manquant ou trop vieux : rien', () {
    expect(run(null, at(21)), isNull);
    expect(run(at(25), null), isNull);
    expect(run(at(25, pMinutesAgo: 91), at(21)), isNull);
    expect(run(at(25), at(21, pMinutesAgo: 91)), isNull);
    expect(run(at(25, pMinutesAgo: 90), at(21)), isNotNull);
  });

  test('deux capteurs à moins d’un mètre d’écart : rien', () {
    expect(run(at(25), at(21), pHighM: 1.4, pLowM: 0.5), isNull);
    expect(run(at(25), at(21), pHighM: 1.5, pLowM: 0.5), isNotNull);
  });
}
