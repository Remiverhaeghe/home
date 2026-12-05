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

  testWidgets('neige et jours à venir : icônes, extrêmes, pluie, neige et vent', (pTester) async {
    await _show(
      pTester,
      await _weather(
        pNow: OutdoorNow(
          sky: SkyKind.snow,
          isDay: true,
          temp: -1,
          humidity: 90,
          snowSumCm: 4.5,
          days: [
            DayForecast(
              date: DateTime(2026, 12, 4),
              sky: SkyKind.rain,
              tempMin: 1,
              tempMax: 6,
              rainChance: 80,
              rainMm: 6.2,
              windMaxKmh: 55,
            ),
            DayForecast(
              date: DateTime(2026, 12, 5),
              sky: SkyKind.snow,
              tempMin: -3,
              tempMax: 1,
              snowCm: 3.2,
            ),
            DayForecast(date: DateTime(2026, 12, 6), sky: SkyKind.clear, tempMin: 0, tempMax: 4),
          ],
        ),
      ),
    );

    expect(find.text('Neige : 4.5 cm'), findsOneWidget);
    expect(find.byIcon(Icons.ac_unit), findsNWidgets(2));
    expect(find.byKey(const Key('dash-forecast-days')), findsOneWidget);
    expect(find.byKey(const Key('dash-forecast-2026-12-04')), findsOneWidget);
    expect(find.text('80 % · 6.2 mm'), findsOneWidget);
    expect(find.text('3.2 cm'), findsOneWidget);
    expect(find.text('55 km/h'), findsOneWidget);
    expect(find.byIcon(Icons.thunderstorm), findsNothing);
    // Un jour sans pluie ni neige n'a pas de ligne d'eau
    expect(
      find.descendant(
        of: find.byKey(const Key('dash-forecast-2026-12-06')),
        matching: find.byIcon(Icons.water_drop),
      ),
      findsNothing,
    );
  });

  testWidgets('un jour à venir s\'ouvre heure par heure, une ligne toutes les trois heures', (
    pTester,
  ) async {
    await _show(
      pTester,
      await _weather(
        pNow: OutdoorNow(
          sky: SkyKind.clear,
          isDay: true,
          temp: 3,
          humidity: 60,
          days: [
            DayForecast(
              date: DateTime(2026, 12, 4),
              sky: SkyKind.rain,
              hours: [
                for (var vHour = 0; vHour < 24; vHour++)
                  HourForecast(
                    at: DateTime(2026, 12, 4, vHour),
                    sky: vHour == 6 ? SkyKind.snow : SkyKind.rain,
                    temp: 2,
                    rainChance: 70,
                    rainMm: 0.4,
                    snowCm: vHour == 6 ? 0.5 : 0,
                    windKmh: vHour == 9 ? 45 : 5,
                  ),
              ],
            ),
            DayForecast(date: DateTime(2026, 12, 5), sky: SkyKind.clear),
          ],
        ),
      ),
    );

    await pTester.tap(find.byKey(const Key('dash-forecast-tap-2026-12-04')));
    await pTester.pumpAndSettle();

    expect(find.byKey(const Key('dash-day-hours')), findsOneWidget);
    expect(find.byKey(const Key('dash-hours-chart')), findsOneWidget);
    expect(find.textContaining('Température sur la journée'), findsOneWidget);
    for (final vHour in [0, 3, 6, 9, 12, 15, 18, 21]) {
      expect(find.byKey(Key('dash-hour-$vHour')), findsOneWidget);
    }
    expect(find.byKey(const Key('dash-hour-4')), findsNothing);
    expect(find.text('45 km/h'), findsOneWidget);
    expect(find.text('0.5 cm'), findsOneWidget);
  });

  testWidgets('un jour sans détail horaire le dit', (pTester) async {
    await _show(
      pTester,
      await _weather(
        pNow: OutdoorNow(
          sky: SkyKind.clear,
          isDay: true,
          temp: 3,
          humidity: 60,
          days: [DayForecast(date: DateTime(2026, 12, 4), sky: SkyKind.clear)],
        ),
      ),
    );

    await pTester.tap(find.byKey(const Key('dash-forecast-tap-2026-12-04')));
    await pTester.pumpAndSettle();

    expect(find.text('Pas de détail horaire pour ce jour.'), findsOneWidget);
  });

  testWidgets('gel et neige annoncés pour demain, un fond de brume par brouillard', (
    pTester,
  ) async {
    await _show(
      pTester,
      await _weather(
        pNow: OutdoorNow(
          sky: SkyKind.fog,
          isDay: true,
          temp: 2,
          humidity: 99,
          days: [
            DayForecast(
              date: DateTime(2026, 12, 4),
              sky: SkyKind.snow,
              tempMin: -3,
              tempMax: 1,
              snowCm: 4,
            ),
          ],
        ),
      ),
    );

    expect(find.byKey(const Key('dash-warning-frost')), findsOneWidget);
    expect(find.byKey(const Key('dash-warning-snow')), findsOneWidget);
    expect(find.textContaining('Gel annoncé demain'), findsOneWidget);
    expect(find.textContaining('Neige annoncée demain (4.0 cm)'), findsOneWidget);
    expect(find.byKey(const Key('dash-outside-backdrop')), findsOneWidget);
  });

  testWidgets('par ciel clair, pas de fond ni d\'avertissement', (pTester) async {
    await _show(
      pTester,
      await _weather(
        pNow: OutdoorNow(
          sky: SkyKind.clear,
          isDay: true,
          temp: 12,
          humidity: 50,
          days: [DayForecast(date: DateTime(2026, 12, 4), sky: SkyKind.clear, tempMin: 6)],
        ),
      ),
    );

    expect(find.byKey(const Key('dash-outside-backdrop')), findsNothing);
    expect(find.byKey(const Key('dash-warning-frost')), findsNothing);
  });

  testWidgets('sans jours à venir, pas de bloc de prévisions', (pTester) async {
    await _show(pTester, await _weather(pNow: rainy));

    expect(find.byKey(const Key('dash-forecast-days')), findsNothing);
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
