import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/period_compare.dart';
import 'package:home/logic/reading.dart';

void main() {
  /// Un relevé toutes les deux heures, du 1er au 30 novembre, à [pTemp] avant le 15 et [pAfter] ensuite.
  List<Reading> november({double pTemp = 18, double pAfter = 20}) => [
    for (var vHour = 0; vHour < 30 * 12; vHour++)
      Reading(
        at: DateTime(2026, 11, 1).add(Duration(hours: vHour * 2)),
        temp: vHour < 14 * 12 ? pTemp : pAfter,
        humidity: vHour < 14 * 12 ? 60 : 50,
      ),
  ];

  test('une période compte les jours entiers, du premier au dernier compris', () {
    final vRange = DayRange(DateTime(2026, 11, 3, 15), DateTime(2026, 11, 9, 2));

    expect(vRange.days, 7);
    expect(vRange.start, DateTime(2026, 11, 3));
    expect(vRange.end, DateTime(2026, 11, 10));
    expect(DayRange(DateTime(2026, 11, 30), DateTime(2026, 11, 30)).end, DateTime(2026, 12));
  });

  test('les statistiques d\'une période donnent moyennes et extrêmes', () {
    final vStats = periodStats(
      november(),
      DayRange(DateTime(2026, 11, 1), DateTime(2026, 11, 7)),
    )!;

    expect(vStats.count, 7 * 12);
    expect(vStats.tempMean, 18);
    expect(vStats.tempMin, 18);
    expect(vStats.tempMax, 18);
    expect(vStats.humidityMean, 60);
  });

  test('sous douze relevés, la période n\'est pas jugée', () {
    final vShort = [
      for (var vIndex = 0; vIndex < 11; vIndex++)
        Reading(at: DateTime(2026, 11, 1, vIndex), temp: 18, humidity: 50),
    ];

    expect(periodStats(vShort, DayRange(DateTime(2026, 11, 1), DateTime(2026, 11, 1))), isNull);
  });

  test('la comparaison donne l\'écart de la seconde période sur la première', () {
    final vCompare = comparePeriods(
      november(),
      DayRange(DateTime(2026, 11, 1), DateTime(2026, 11, 7)),
      DayRange(DateTime(2026, 11, 16), DateTime(2026, 11, 22)),
    )!;

    expect(vCompare.tempChange, 2);
    expect(vCompare.humidityChange, -10);
  });

  test('une période sans relevé empêche de comparer', () {
    expect(
      comparePeriods(
        november(),
        DayRange(DateTime(2026, 11, 1), DateTime(2026, 11, 7)),
        DayRange(DateTime(2026, 12, 1), DateTime(2026, 12, 7)),
      ),
      isNull,
    );
  });

  test('les deux dernières semaines finies ne comprennent pas aujourd\'hui', () {
    final (vFirst, vSecond) = lastTwoWeeks(DateTime(2026, 11, 29, 10));

    expect(vFirst.from, DateTime(2026, 11, 15));
    expect(vFirst.to, DateTime(2026, 11, 21));
    expect(vSecond.from, DateTime(2026, 11, 22));
    expect(vSecond.to, DateTime(2026, 11, 28));
    expect(vFirst.days, 7);
    expect(vSecond.days, 7);
  });

  test('les deux derniers mois finis, y compris à cheval sur l\'année', () {
    final (vFirst, vSecond) = lastTwoMonths(DateTime(2026, 11, 29));

    expect(vFirst.from, DateTime(2026, 9));
    expect(vFirst.to, DateTime(2026, 9, 30));
    expect(vSecond.from, DateTime(2026, 10));
    expect(vSecond.to, DateTime(2026, 10, 31));

    final (vJan, vFeb) = lastTwoMonths(DateTime(2027, 2, 10));

    expect(vJan.from, DateTime(2026, 12));
    expect(vFeb.from, DateTime(2027, 1));
    expect(vFeb.to, DateTime(2027, 1, 31));
  });
}
