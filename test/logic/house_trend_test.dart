import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/house.dart';
import 'package:home/logic/house_trend.dart';
import 'package:home/logic/reading.dart';

final _now = DateTime(2026, 12, 7, 12);

const _house = House(
  places: {
    'Salon': SensorPlace(room: 'Salon'),
    'Dehors': SensorPlace(outdoor: true),
  },
);

Sensor _sensor(String pName, Map<int, double> pTempsByDaysAgo) => Sensor(
  name: pName,
  readings: [
    for (final vEntry in pTempsByDaysAgo.entries)
      Reading(
        at: _now.subtract(Duration(days: vEntry.key)),
        temp: vEntry.value,
        humidity: 50,
      ),
  ],
);

void main() {
  test('moyenne de la semaine et écart avec la semaine d\'avant, dehors exclu', () {
    final vSensors = [
      _sensor('Salon', {2: 20, 4: 22, 9: 18}),
      _sensor('Dehors', {2: -5, 9: -5}),
    ];

    final vTrend = houseWeekTrend(vSensors, _house, _now)!;

    expect(vTrend.temp, 21);
    expect(vTrend.delta, 3);
  });

  test('sans semaine d\'avant, pas d\'écart', () {
    final vTrend = houseWeekTrend(
      [
        _sensor('Salon', {1: 19}),
      ],
      _house,
      _now,
    )!;

    expect(vTrend.temp, 19);
    expect(vTrend.delta, isNull);
  });

  test('sans relevé d\'intérieur cette semaine, rien', () {
    expect(
      houseWeekTrend(
        [
          _sensor('Salon', {10: 19}),
        ],
        _house,
        _now,
      ),
      isNull,
    );
    expect(
      houseWeekTrend(
        [
          _sensor('Dehors', {1: 3}),
        ],
        _house,
        _now,
      ),
      isNull,
    );
    expect(houseWeekTrend(const [], _house, _now), isNull);
  });
}
