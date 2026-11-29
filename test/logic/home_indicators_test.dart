import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/home_indicators.dart';
import 'package:home/logic/house.dart';
import 'package:home/logic/reading.dart';
import 'package:home/logic/sensor_list.dart';

final _now = DateTime(2026, 11, 29, 12);

Sensor _sensor(String pName, double pTemp, double pHumidity, {Duration age = Duration.zero}) =>
    Sensor(
      name: pName,
      readings: [Reading(at: _now.subtract(age), temp: pTemp, humidity: pHumidity)],
    );

void main() {
  final vSensors = [
    _sensor('salon', 21, 45),
    _sensor('chambre', 17, 62),
    _sensor('bureau', 19, 50),
    _sensor('dehors', 4, 90),
    _sensor('vieux', 12, 80, age: const Duration(days: 3)),
  ];
  const vHouse = House(places: {'dehors': SensorPlace(outdoor: true)});

  Map<HomeIndicator, IndicatorValue> values(List<HomeIndicator> pChosen) => {
    for (final vValue in indicatorValues(pChosen, vSensors, vHouse, _now)) vValue.kind: vValue,
  };

  test('le dehors et les relevés de plus de six heures n\'entrent pas dans les pièces', () {
    final vValues = values(HomeIndicator.values);

    expect(vValues[HomeIndicator.coldest]!.value, 17);
    expect(vValues[HomeIndicator.coldest]!.sensor!.name, 'chambre');
    expect(vValues[HomeIndicator.warmest]!.value, 21);
    expect(vValues[HomeIndicator.mostHumid]!.value, 62);
    expect(vValues[HomeIndicator.mostHumid]!.sensor!.name, 'chambre');
    expect(vValues[HomeIndicator.average]!.value, closeTo((21 + 17 + 19) / 3, 1e-9));
  });

  test('les capteurs muets depuis plus d\'un jour sont comptés, dehors compris', () {
    expect(values([HomeIndicator.silent])[HomeIndicator.silent]!.value, 1);
  });

  test('sans mesure récente, la valeur est vide', () {
    final vValues = indicatorValues(
      [HomeIndicator.coldest, HomeIndicator.average],
      [_sensor('vieux', 12, 80, age: const Duration(days: 3))],
      const House(),
      _now,
    );

    expect(vValues.every((pValue) => pValue.value == null), isTrue);
  });

  test('l\'ordre du choix est gardé et quatre indicateurs au plus sont calculés', () {
    final vValues = indicatorValues(HomeIndicator.values, vSensors, vHouse, _now);

    expect(vValues.map((pValue) => pValue.kind), HomeIndicator.values.take(maxIndicators));
  });

  group('rangement dans liste.json', () {
    test('les indicateurs reviennent dans l\'ordre, sans doublon ni valeur inconnue', () {
      final vPrefs = parseListPrefs(
        '{"version":1,"indicators":["average","warmest","average","inconnu","coldest",'
        '"mostHumid","silent"]}',
      );

      expect(vPrefs.indicators, [
        HomeIndicator.average,
        HomeIndicator.warmest,
        HomeIndicator.coldest,
        HomeIndicator.mostHumid,
      ]);
    });

    test('un ancien fichier sans indicateurs se relit tel quel', () {
      expect(parseListPrefs('{"version":1,"sort":"name"}').indicators, isEmpty);
    });

    test('l\'écriture puis la relecture redonnent le même choix', () {
      const vPrefs = ListPrefs(indicators: [HomeIndicator.silent, HomeIndicator.coldest]);

      expect(parseListPrefs(listPrefsJson(vPrefs)).indicators, vPrefs.indicators);
    });
  });
}
