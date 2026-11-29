import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/last_year.dart';
import 'package:home/logic/reading.dart';

void main() {
  final vNow = DateTime(2026, 11, 29, 12);

  /// Un relevé par heure sur [pHours] heures qui se terminent à [pEnd].
  List<Reading> hourly(DateTime pEnd, int pHours, double pTemp, double pHumidity) => [
    for (var vHour = 0; vHour < pHours; vHour++)
      Reading(
        at: pEnd.subtract(Duration(hours: vHour)),
        temp: pTemp,
        humidity: pHumidity,
      ),
  ];

  test('les trente derniers jours contre les mêmes dates un an plus tôt', () {
    final vReadings = [
      ...hourly(DateTime(2025, 11, 29, 12), 200, 18.5, 60),
      ...hourly(vNow, 200, 19.5, 55),
    ];

    final vCompare = sameWindowLastYear(vReadings, vNow)!;

    expect(vCompare.tempNow, closeTo(19.5, 1e-9));
    expect(vCompare.tempBefore, closeTo(18.5, 1e-9));
    expect(vCompare.tempDelta, closeTo(1, 1e-9));
    expect(vCompare.humidityDelta, closeTo(-5, 1e-9));
    expect(vCompare.days, 30);
  });

  test('sans relevés de l\'an dernier, rien n\'est comparé', () {
    expect(sameWindowLastYear(hourly(vNow, 200, 19, 50), vNow), isNull);
  });

  test('sans relevés récents, rien n\'est comparé', () {
    expect(sameWindowLastYear(hourly(DateTime(2025, 11, 29, 12), 200, 19, 50), vNow), isNull);
  });

  test('pas assez de relevés d\'un côté : rien n\'est comparé', () {
    final vReadings = [
      ...hourly(DateTime(2025, 11, 29, 12), lastYearMinReadings - 1, 18, 60),
      ...hourly(vNow, 200, 19, 55),
    ];

    expect(sameWindowLastYear(vReadings, vNow), isNull);
  });

  test('la période se règle en jours', () {
    final vReadings = [
      ...hourly(DateTime(2025, 11, 29, 12), 100, 18, 60),
      ...hourly(vNow, 100, 19, 55),
    ];

    expect(sameWindowLastYear(vReadings, vNow, pDays: 7), isNotNull);
    expect(sameWindowLastYear(vReadings, vNow, pDays: 7)!.days, 7);
  });
}
