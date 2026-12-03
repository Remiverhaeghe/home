import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/house.dart';
import 'package:home/logic/outdoor_now.dart';
import 'package:home/logic/reading.dart';
import 'package:home/state/weather_controller.dart';
import 'package:home/storage/weather_store.dart';
import 'package:home/ui/dashboard_outside_card.dart';

import '../support/fake_weather.dart';
import '../support/localized.dart';

const _place = HouseLocation(label: 'Maison', latitude: 45.7, longitude: 4.8);
final _now = DateTime(2026, 12, 3, 19);

Future<WeatherController> _weather({OutdoorNow? pNow, bool pEnabled = true}) async {
  final vLink = FakeWeatherLink([Reading(at: DateTime(2026, 12, 3, 18), temp: 5, humidity: 85)])
    ..conditionsNow = pNow;
  final vController = WeatherController(MemoryWeatherStore(), vLink, clock: () => _now);
  await vController.setEnabled(pEnabled: pEnabled);
  await vController.refresh(_place);

  return vController;
}

Future<void> _show(
  WidgetTester pTester,
  WeatherController? pWeather, {
  List<Sensor> pSensors = const [],
}) async {
  pTester.view.physicalSize = const Size(1080, 3000);
  pTester.view.devicePixelRatio = 3;
  addTearDown(pTester.view.reset);
  await pTester.pumpWidget(
    localized(
      Scaffold(
        body: SingleChildScrollView(
          child: DashboardOutsideCard(
            weather: pWeather,
            sensors: pSensors,
            house: const House(),
            now: _now,
          ),
        ),
      ),
    ),
  );
}

Icon _icon(WidgetTester pTester) =>
    pTester.widget<Icon>(find.byKey(const Key('dash-outside-icon')));

void main() {
  const rainy = OutdoorNow(
    sky: SkyKind.rain,
    isDay: false,
    temp: 4,
    humidity: 90,
    apparent: 1.5,
    windKmh: 20,
    windDegrees: 225,
    tempMin: 2,
    tempMax: 8,
    rainChance: 70,
    rainSumMm: 4.2,
  );

  testWidgets('météo coupée : le message d\'avant', (pTester) async {
    await _show(pTester, await _weather(pEnabled: false));
    expect(find.textContaining('La météo extérieure est coupée'), findsOneWidget);
    expect(find.byKey(const Key('dash-outside-sky')), findsNothing);
  });

  testWidgets('conditions complètes : ciel, ressenti, vent, pluie, extrêmes', (pTester) async {
    await _show(pTester, await _weather(pNow: rainy));
    expect(_icon(pTester).icon, Icons.water_drop);
    expect(find.text('Pluie · ressenti 1,5 °C'), findsOneWidget);
    expect(find.text('Min 2,0 °C, max 8,0 °C'), findsOneWidget);
    expect(find.text('Vent 20 km/h du SO'), findsOneWidget);
    expect(find.text('Pluie : 70 % de chances, 4.2 mm'), findsOneWidget);
  });

  testWidgets('la nuit, un ciel dégagé est une lune ; le jour, un soleil', (pTester) async {
    await _show(
      pTester,
      await _weather(
        pNow: const OutdoorNow(sky: SkyKind.clear, isDay: false, temp: 3, humidity: 60),
      ),
    );
    expect(_icon(pTester).icon, Icons.nightlight_round);
    await _show(
      pTester,
      await _weather(
        pNow: const OutdoorNow(sky: SkyKind.clear, isDay: true, temp: 3, humidity: 60),
      ),
    );
    await pTester.pump();
    expect(_icon(pTester).icon, Icons.wb_sunny);
  });

  testWidgets('sans conditions : température et humidité de l\'archive', (pTester) async {
    await _show(pTester, await _weather());
    expect(find.text('5,0 °C · 85 %'), findsOneWidget);
    expect(find.byKey(const Key('dash-outside-sky')), findsNothing);
  });

  testWidgets('pas de pluie prévue', (pTester) async {
    await _show(
      pTester,
      await _weather(
        pNow: const OutdoorNow(
          sky: SkyKind.clear,
          isDay: true,
          temp: 9,
          humidity: 50,
          rainChance: 5,
          rainSumMm: 0,
        ),
      ),
    );
    expect(find.text('Pas de pluie prévue'), findsOneWidget);
  });

  testWidgets('écart avec dedans : température et effet d\'une aération', (pTester) async {
    final vSensors = [
      Sensor(
        name: 'S1',
        readings: [Reading(at: _now, temp: 20, humidity: 50)],
      ),
    ];
    await _show(pTester, await _weather(pNow: rainy), pSensors: vSensors);
    expect(find.byKey(const Key('dash-outside-gap')), findsOneWidget);
    expect(find.textContaining('16,0'), findsOneWidget);
    expect(find.byKey(const Key('dash-outside-air')), findsOneWidget);
  });

  testWidgets('sans capteur récent : pas d\'écart', (pTester) async {
    await _show(pTester, await _weather(pNow: rainy));
    expect(find.byKey(const Key('dash-outside-gap')), findsNothing);
  });

  test('moyenne des pièces : les relevés trop vieux et le dehors sont écartés', () {
    final vSensors = [
      Sensor(
        name: 'A',
        readings: [Reading(at: _now, temp: 20, humidity: 40)],
      ),
      Sensor(
        name: 'B',
        readings: [Reading(at: _now, temp: 22, humidity: 60)],
      ),
      Sensor(
        name: 'Vieux',
        readings: [Reading(at: _now.subtract(const Duration(days: 2)), temp: 5, humidity: 90)],
      ),
    ];
    final vMean = insideMean(vSensors, const House(), _now)!;
    expect(vMean.temp, 21);
    expect(vMean.humidity, 50);
    expect(insideMean(const [], const House(), _now), isNull);
  });
}
