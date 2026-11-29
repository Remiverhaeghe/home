import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/reading.dart';
import 'package:home/logic/season_compare.dart';

/// Douze relevés par jour, de [pFrom] (inclus) à [pTo] (exclu), à la température donnée.
List<Reading> _days(DateTime pFrom, DateTime pTo, double Function(DateTime pDay) pTemp) {
  final vList = <Reading>[];
  for (var vDay = pFrom; vDay.isBefore(pTo); vDay = DateTime(vDay.year, vDay.month, vDay.day + 1)) {
    for (var vHour = 0; vHour < 24; vHour += 2) {
      vList.add(
        Reading(
          at: DateTime(vDay.year, vDay.month, vDay.day, vHour),
          temp: pTemp(vDay),
          humidity: 50,
        ),
      );
    }
  }

  return vList;
}

void main() {
  final vNow = DateTime(2026, 11, 29, 12);

  test('la saison en cours est comparée à la même période de la précédente', () {
    final vReadings = [
      ..._days(DateTime(2025, 10), DateTime(2025, 11, 29), (_) => 17),
      ..._days(DateTime(2026, 10), DateTime(2026, 11, 29), (_) => 19),
    ];

    final vResult = compareSeasons(vReadings, vNow)!;

    expect(vResult.elapsedDays, 59);
    expect(vResult.current.meanTemp, 19);
    expect(vResult.current.coolDays, 0);
    expect(vResult.previous.meanTemp, 17);
    expect(vResult.previous.coolDays, 59);
    expect(vResult.tempGap, 2);
  });

  test('seule la période équivalente de l\'an dernier compte', () {
    final vReadings = [
      ..._days(DateTime(2025, 10), DateTime(2025, 11, 29), (_) => 20),
      ..._days(DateTime(2025, 11, 29), DateTime(2026, 3), (_) => 5),
      ..._days(DateTime(2026, 10), DateTime(2026, 11, 29), (_) => 20),
    ];

    expect(compareSeasons(vReadings, vNow)!.previous.meanTemp, 20);
  });

  test('sans saison précédente ou avec trop peu de jours, pas de comparaison', () {
    final vCurrent = _days(DateTime(2026, 10), DateTime(2026, 11, 29), (_) => 19);
    expect(compareSeasons(vCurrent, vNow), isNull);

    final vShort = [..._days(DateTime(2025, 10), DateTime(2025, 10, 5), (_) => 17), ...vCurrent];
    expect(compareSeasons(vShort, vNow), isNull);
    expect(compareSeasons(const [], vNow), isNull);
  });

  test('en tout début de saison, il est trop tôt', () {
    final vReadings = [
      ..._days(DateTime(2025, 10), DateTime(2025, 10, 4), (_) => 17),
      ..._days(DateTime(2026, 10), DateTime(2026, 10, 4), (_) => 19),
    ];

    expect(compareSeasons(vReadings, DateTime(2026, 10, 4, 12)), isNull);
  });

  test('un jour avec moins de 12 relevés ne compte pas', () {
    final vReadings =
        [
          ..._days(DateTime(2025, 10), DateTime(2025, 11, 29), (_) => 17),
          ..._days(DateTime(2026, 10), DateTime(2026, 11, 29), (_) => 19),
        ]..removeWhere(
          (pReading) => pReading.at.year == 2026 && pReading.at.month == 10 && pReading.at.hour > 4,
        );

    expect(compareSeasons(vReadings, vNow)!.current.days, 28);
  });
}
