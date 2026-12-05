import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/reading.dart';
import 'package:home/logic/tomorrow_advice.dart';
import 'package:home/logic/units.dart';

final _now = DateTime(2026, 12, 7, 20, 30);

List<Reading> _day(DateTime pDay, double pTemp) => [
  for (var vHour = 0; vHour < 24; vHour++)
    Reading(at: DateTime(pDay.year, pDay.month, pDay.day, vHour), temp: pTemp, humidity: 70),
];

void main() {
  test('sans prévision, rien à dire', () {
    expect(tomorrowAdvice(pForecast: const [], pArchive: const [], pNow: _now), isEmpty);
  });

  test('un gel demain est annoncé avec son minimum', () {
    final vLines = tomorrowAdvice(
      pForecast: _day(DateTime(2026, 12, 8), -3.5),
      pArchive: const [],
      pNow: _now,
    );

    expect(vLines, ['gel annoncé (-3,5 °C au plus bas)']);
  });

  test('une journée chaude demain est annoncée', () {
    final vLines = tomorrowAdvice(
      pForecast: _day(DateTime(2026, 12, 8), 31),
      pArchive: const [],
      pNow: _now,
    );

    expect(vLines, ['journée chaude annoncée (31,0 °C)']);
  });

  test('le gel de ce soir ou d\'après-demain ne compte pas pour demain', () {
    final vForecast = [..._day(DateTime(2026, 12, 7), -2), ..._day(DateTime(2026, 12, 9), -2)];

    expect(tomorrowAdvice(pForecast: vForecast, pArchive: const [], pNow: _now), isEmpty);
  });

  test('une nuit plus froide que les précédentes conseille de chauffer plus tôt', () {
    final vArchive = [
      for (var vBack = 1; vBack <= 5; vBack++) ..._day(DateTime(2026, 12, 7 - vBack), 6),
    ];
    final vForecast = [
      for (var vHour = 22; vHour < 24; vHour++)
        Reading(at: DateTime(2026, 12, 7, vHour), temp: 1, humidity: 70),
      for (var vHour = 0; vHour < 8; vHour++)
        Reading(at: DateTime(2026, 12, 8, vHour), temp: 1, humidity: 70),
    ];

    final vLines = tomorrowAdvice(pForecast: vForecast, pArchive: vArchive, pNow: _now);

    expect(vLines.single, contains('chauffer'));
    expect(vLines.single, contains('min plus tôt'));
  });

  test('le gel annoncé s\'écrit dans l\'unité choisie', () {
    final vLines = tomorrowAdvice(
      pForecast: _day(DateTime(2026, 12, 8), -5),
      pArchive: const [],
      pNow: _now,
      pUnits: Units(temperature: TemperatureUnit.fahrenheit),
    );

    expect(vLines, ['gel annoncé (23,0 °F au plus bas)']);
  });
}
