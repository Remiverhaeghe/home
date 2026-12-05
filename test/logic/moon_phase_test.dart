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
}
