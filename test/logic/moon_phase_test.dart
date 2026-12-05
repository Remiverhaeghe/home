import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/moon_phase.dart';

void main() {
  test('nouvelle lune : rien d\'éclairé', () {
    final vPhase = moonPhase(DateTime.utc(2026, 1, 18, 20));

    expect(vPhase.name, MoonPhaseName.newMoon);
    expect(vPhase.fraction, lessThan(0.02));
  });

  test('pleine lune : tout le disque éclairé', () {
    final vPhase = moonPhase(DateTime.utc(2026, 1, 3, 10));

    expect(vPhase.name, MoonPhaseName.fullMoon);
    expect(vPhase.fraction, greaterThan(0.98));
  });

  test('premier quartier : la moitié, qui grandit', () {
    final vPhase = moonPhase(DateTime.utc(2026, 1, 26, 5));

    expect(vPhase.name, MoonPhaseName.firstQuarter);
    expect(vPhase.fraction, closeTo(0.5, 0.06));
    expect(vPhase.waxing, isTrue);
  });

  test('dernier quartier : la moitié, qui décroît', () {
    // Trois quarts de lunaison après la nouvelle lune de référence
    final vPhase = moonPhase(
      DateTime.utc(2000, 1, 6, 18, 14).add(Duration(hours: (synodicMonth * 0.75 * 24).round())),
    );

    expect(vPhase.name, MoonPhaseName.lastQuarter);
    expect(vPhase.fraction, closeTo(0.5, 0.06));
    expect(vPhase.waxing, isFalse);
  });

  test('croissants et gibbeuses entre les quartiers', () {
    expect(moonPhase(DateTime.utc(2026, 1, 21)).name, MoonPhaseName.waxingCrescent);
    expect(moonPhase(DateTime.utc(2026, 1, 29)).name, MoonPhaseName.waxingGibbous);
    expect(moonPhase(DateTime.utc(2026, 1, 6)).name, MoonPhaseName.waningGibbous);
    expect(moonPhase(DateTime.utc(2026, 1, 14)).name, MoonPhaseName.waningCrescent);
  });

  test('l\'âge reste dans la lunaison, y compris avant la date de référence', () {
    for (final vAt in [
      DateTime.utc(1990, 5, 5),
      DateTime.utc(2000, 1, 6),
      DateTime.utc(2040, 7, 1),
    ]) {
      final vPhase = moonPhase(vAt);

      expect(vPhase.age, inInclusiveRange(0, synodicMonth));
      expect(vPhase.fraction, inInclusiveRange(0, 1));
    }
  });

  test('la prochaine pleine lune est dans le futur, à moins d\'une lunaison', () {
    for (final vAt in [
      DateTime.utc(2026, 1, 18),
      DateTime.utc(2026, 1, 3, 12),
      DateTime.utc(2026, 12, 5),
    ]) {
      final vNext = nextFullMoon(vAt);

      expect(vNext.isAfter(vAt), isTrue);
      expect(vNext.difference(vAt).inDays, lessThanOrEqualTo(30));
      expect(moonPhase(vNext).fraction, greaterThan(0.99));
    }
  });

  test('de la nouvelle lune à la pleine lune : une demi-lunaison', () {
    final vNew = DateTime.utc(2026, 1, 18, 20);

    expect(nextFullMoon(vNew).difference(vNew).inHours, closeTo(synodicMonth * 12, 20));
  });
}
