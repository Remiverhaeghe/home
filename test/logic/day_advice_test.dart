import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/day_advice.dart';
import 'package:home/logic/reading.dart';

final _now = DateTime(2026, 12, 7, 9);

List<Reading> _day(DateTime pDay, double pTemp) => [
  for (var vHour = 0; vHour < 24; vHour++)
    Reading(at: DateTime(pDay.year, pDay.month, pDay.day, vHour), temp: pTemp, humidity: 70),
];

void main() {
  test('sans prévision, rien à conseiller', () {
    expect(dayAdvice(pForecast: const [], pArchive: const [], pNow: _now), isEmpty);
  });

  test('un gel aujourd\'hui puis une journée chaude demain, aujourd\'hui d\'abord', () {
    final vForecast = [..._day(DateTime(2026, 12, 8), 31), ..._day(DateTime(2026, 12, 7), -2)];

    final vAdvice = dayAdvice(pForecast: vForecast, pArchive: const [], pNow: _now);

    expect(vAdvice.map((pAdvice) => pAdvice.kind), [AdviceKind.frost, AdviceKind.hot]);
    expect(vAdvice.map((pAdvice) => pAdvice.today), [true, false]);
    expect(vAdvice.first.value, -2);
    expect(vAdvice.last.value, 31);
  });

  test('une journée douce ne donne aucun conseil', () {
    expect(
      dayAdvice(
        pForecast: [..._day(DateTime(2026, 12, 7), 10), ..._day(DateTime(2026, 12, 8), 12)],
        pArchive: const [],
        pNow: _now,
      ),
      isEmpty,
    );
  });
}
