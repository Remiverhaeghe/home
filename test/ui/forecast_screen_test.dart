import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/house.dart';
import 'package:home/logic/reading.dart';
import 'package:home/state/weather_controller.dart';
import 'package:home/storage/weather_store.dart';
import 'package:home/ui/forecast_screen.dart';

import '../support/fake_weather.dart';
import '../support/localized.dart';

const _lyon = HouseLocation(label: 'Lyon', latitude: 45.76, longitude: 4.83);
final _now = DateTime(2026, 11, 27, 12);

/// Prévision fictive : vendredi doux, samedi glacial, dimanche brûlant.
List<Reading> _forecast() => [
  for (var vHour = 0; vHour < 24; vHour++) ...[
    Reading(at: DateTime(2026, 11, 27, vHour), temp: 8, humidity: 80),
    Reading(at: DateTime(2026, 11, 28, vHour), temp: -3, humidity: 90),
    Reading(at: DateTime(2026, 11, 29, vHour), temp: 32, humidity: 40),
  ],
];

void main() {
  Future<WeatherController> weather(
    WidgetTester pTester, {
    required bool pEnabled,
    List<Reading> pForecastReadings = const [],
  }) async {
    final vController = WeatherController(
      MemoryWeatherStore(),
      FakeWeatherLink([], pForecastReadings),
      clock: () => _now,
    );
    await vController.load();
    await vController.setEnabled(pEnabled: pEnabled);
    if (pEnabled) {
      await vController.refresh(_lyon);
    }

    return vController;
  }

  Future<void> show(WidgetTester pTester, WeatherController pWeather, List<Sensor> pSensors) =>
      pTester.pumpWidget(
        localized(ForecastScreen(weather: pWeather, sensors: pSensors, clock: () => _now)),
      );

  testWidgets('météo non autorisée : l\'écran le dit', (pTester) async {
    await show(pTester, await weather(pTester, pEnabled: false), const []);

    expect(find.byKey(const Key('forecast-off')), findsOneWidget);
  });

  testWidgets('une pièce chaude reçoit le conseil de rafraîchir la nuit', (pTester) async {
    final vSensors = [
      Sensor(
        name: 'Salon',
        readings: [Reading(at: DateTime(2026, 11, 27, 11), temp: 27, humidity: 50)],
      ),
      Sensor(
        name: 'Chambre',
        readings: [Reading(at: DateTime(2026, 11, 27, 11), temp: 20, humidity: 50)],
      ),
    ];
    await show(
      pTester,
      await weather(pTester, pEnabled: true, pForecastReadings: _forecast()),
      vSensors,
    );

    expect(find.byKey(const Key('advice-cooling-Salon')), findsOneWidget);
    expect(find.byKey(const Key('advice-cooling-Chambre')), findsNothing);
  });

  testWidgets('autorisée mais sans prévision reçue : message d\'attente', (pTester) async {
    await show(pTester, await weather(pTester, pEnabled: true), const []);

    expect(find.byKey(const Key('forecast-empty')), findsOneWidget);
  });

  testWidgets('gel, chaleur et moment pour aérer sont annoncés', (pTester) async {
    final vSensors = [
      Sensor(
        name: 'Chambre',
        readings: [Reading(at: DateTime(2026, 11, 27, 11), temp: 20, humidity: 70)],
      ),
    ];
    await show(
      pTester,
      await weather(pTester, pEnabled: true, pForecastReadings: _forecast()),
      vSensors,
    );

    expect(find.byKey(const Key('advice-frost')), findsOneWidget);
    expect(find.byKey(const Key('advice-hot')), findsOneWidget);
    expect(find.byKey(const Key('advice-airing-Chambre')), findsOneWidget);
    expect(find.byKey(const Key('advice-assumptions')), findsOneWidget);
    expect(find.byKey(const Key('advice-nothing')), findsNothing);
  });

  testWidgets('rien d\'exceptionnel : la phrase le dit', (pTester) async {
    final vCalm = [
      for (var vHour = 0; vHour < 24; vHour++)
        Reading(at: DateTime(2026, 11, 27, vHour), temp: 12, humidity: 60),
    ];
    await show(pTester, await weather(pTester, pEnabled: true, pForecastReadings: vCalm), const []);

    expect(find.byKey(const Key('advice-nothing')), findsOneWidget);
  });
}
