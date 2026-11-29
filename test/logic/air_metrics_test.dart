import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/air_metrics.dart';
import 'package:home/logic/reading.dart';

final _now = DateTime(2026, 12, 10, 12);

Reading _at(DateTime pAt, double pTemp, [double pHumidity = 50]) =>
    Reading(at: pAt, temp: pTemp, humidity: pHumidity);

void main() {
  test('point de rosée : 20 °C et 50 % donnent environ 9,3 °C, et 100 % donne la température', () {
    expect(dewPoint(20, 50), closeTo(9.26, 0.05));
    expect(dewPoint(20, 100), closeTo(20, 1e-6));
    expect(dewPoint(-5, 80), lessThan(-5));
  });

  test('point de rosée : sans humidité ou avec une valeur impossible, rien', () {
    expect(dewPoint(20, 0), isNull);
    expect(dewPoint(20, 101), isNull);
    expect(dewPoint(double.nan, 50), isNull);
  });

  test('humidité absolue : environ 8,6 g/m³ à 20 °C et 50 %, nulle sans humidité', () {
    expect(absoluteHumidity(20, 50), closeTo(8.6, 0.1));
    expect(absoluteHumidity(20, 0), 0);
    expect(absoluteHumidity(30, 50), greaterThan(absoluteHumidity(20, 50)));
  });

  test('les tranches d\'humidité suivent 30, 60 et 70 %', () {
    expect(humidityBand(29.9), HumidityBand.dry);
    expect(humidityBand(30), HumidityBand.comfortable);
    expect(humidityBand(60), HumidityBand.comfortable);
    expect(humidityBand(60.1), HumidityBand.humid);
    expect(humidityBand(69.9), HumidityBand.humid);
    expect(humidityBand(70), HumidityBand.veryHumid);
  });

  group('cycles de chauffe', () {
    List<Reading> series(List<double> pTemps) => [
      for (var vIndex = 0; vIndex < pTemps.length; vIndex++)
        _at(_now.subtract(Duration(minutes: (pTemps.length - vIndex) * 20)), pTemps[vIndex]),
    ];

    test('deux montées et deux redescentes font deux cycles', () {
      expect(temperatureCycles(series([18, 19, 20, 19, 18, 19, 20, 19]), _now), 2);
    });

    test('un bruit sous le seuil ne fait pas de cycle', () {
      expect(temperatureCycles(series([20, 20.2, 19.9, 20.1, 20, 20.2, 19.9]), _now), 0);
    });

    test('une descente seule, puis une remontée, compte à partir de la première redescente', () {
      expect(temperatureCycles(series([20, 19, 18, 19, 20, 19]), _now), 1);
    });

    test('trop peu de relevés, ou hors fenêtre : zéro', () {
      expect(temperatureCycles(series([18, 20, 18]), _now), 0);
      expect(temperatureCycles(const [], _now), 0);
    });
  });

  group('emplacement', () {
    List<Reading> days(int pCount, double pLow, double pHigh) => [
      for (var vDay = 1; vDay <= pCount; vDay++)
        for (var vHour = 0; vHour < 14; vHour++)
          _at(
            DateTime(2026, 12, 10 - vDay, vHour),
            vHour == 6 ? pHigh : pLow,
          ),
    ];

    test('une amplitude de 10 °C par jour est suspecte', () {
      expect(placementSuspicion(days(5, 15, 26), _now), closeTo(11, 1e-9));
    });

    test('une amplitude normale ne dit rien', () {
      expect(placementSuspicion(days(5, 19, 22), _now), isNull);
    });

    test('moins de trois jours bien relevés : on ne juge pas', () {
      expect(placementSuspicion(days(2, 10, 30), _now), isNull);
      expect(placementSuspicion(const [], _now), isNull);
    });
  });

  group('rythme des relevés', () {
    List<Reading> rate(int pPerDayEarlier, int pPerDayRecent) => [
      for (var vDay = 0; vDay < 9; vDay++)
        for (var vIndex = 0; vIndex < (vDay < 2 ? pPerDayRecent : pPerDayEarlier); vIndex++)
          _at(_now.subtract(Duration(days: vDay, minutes: vIndex)), 20),
    ];

    test('un rythme qui tombe à moins de la moitié est signalé', () {
      final vRatio = readingRateRatio(rate(100, 30), _now);

      expect(vRatio, closeTo(0.3, 1e-9));
      expect(isRateDrop(vRatio!), isTrue);
    });

    test('un rythme tenu n\'est pas une alerte', () {
      expect(isRateDrop(readingRateRatio(rate(100, 90), _now)!), isFalse);
    });

    test('un capteur qui relève peu ne permet pas de juger', () {
      expect(readingRateRatio(rate(10, 1), _now), isNull);
      expect(readingRateRatio(const [], _now), isNull);
    });
  });

  group('jours sans relevé', () {
    test('seuls les jours entre le premier relevé et hier comptent', () {
      final vReadings = [
        _at(DateTime(2026, 12, 3, 9), 20),
        _at(DateTime(2026, 12, 4, 9), 20),
        _at(DateTime(2026, 12, 7, 9), 20),
        _at(DateTime(2026, 12, 9, 9), 20),
      ];

      final vMissing = daysWithoutReadings(vReadings, _now);

      expect(vMissing, [DateTime(2026, 12, 5), DateTime(2026, 12, 6), DateTime(2026, 12, 8)]);
    });

    test('aucun relevé : aucun trou', () {
      expect(daysWithoutReadings(const [], _now), isEmpty);
    });

    test('la fenêtre limite le nombre de jours regardés', () {
      final vReadings = [_at(DateTime(2026, 11, 1, 9), 20), _at(DateTime(2026, 12, 9, 9), 20)];

      expect(daysWithoutReadings(vReadings, _now, pDays: 5), hasLength(4));
    });
  });

  test('le décalage de référence est la référence moins le relevé brut, au dixième', () {
    expect(offsetFromReference(pLastRaw: 20.4, pReference: 19.8), -0.6);
    expect(offsetFromReference(pLastRaw: 20.0, pReference: 20.04), 0);
    expect(offsetFromReference(pLastRaw: double.nan, pReference: 20), isNull);
    expect(offsetFromReference(pLastRaw: 20, pReference: double.infinity), isNull);
  });
}
