import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/home_indicators.dart';
import '../logic/house.dart';
import '../state/house_controller.dart';
import '../state/sensors_controller.dart';
import '../state/weather_controller.dart';
import 'home_indicators_strip.dart';
import 'units_scope.dart';

/// Indicateurs montrés à l'accueil : le moyen, les extrêmes et l'humidité.
const dashboardIndicators = [
  HomeIndicator.average,
  HomeIndicator.coldest,
  HomeIndicator.warmest,
  HomeIndicator.mostHumid,
];

/// Page d'accueil : la météo dehors, l'état de la maison d'un coup d'œil et l'accès aux capteurs.
class DashboardScreen extends StatelessWidget {
  const DashboardScreen({
    super.key,
    required this.controller,
    required this.onShowSensors,
    this.houseController,
    this.weatherController,
    this.clock = DateTime.now,
  });

  final SensorsController controller;
  final HouseController? houseController;
  final WeatherController? weatherController;
  final VoidCallback onShowSensors;
  final DateTime Function() clock;

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);

    return Scaffold(
      appBar: AppBar(title: Text(vTexts.dashTitle)),
      body: ListenableBuilder(
        listenable: Listenable.merge([controller, ?houseController, ?weatherController]),
        builder: (pContext, _) {
          final vSensors = controller.sensors;
          final vHouse = houseController?.house ?? const House();

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _OutsideCard(weather: weatherController),
              const SizedBox(height: 16),
              Text(vTexts.dashInsideTitle, style: Theme.of(pContext).textTheme.titleMedium),
              if (vSensors.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Text(vTexts.dashEmpty, key: const Key('dash-empty')),
                )
              else
                HomeIndicatorsStrip(
                  values: indicatorValues(
                    dashboardIndicators,
                    vSensors,
                    vHouse,
                    clock(),
                    pForecast: weatherController?.forecast ?? const [],
                  ),
                ),
              const SizedBox(height: 16),
              Align(
                alignment: Alignment.centerLeft,
                child: FilledButton.icon(
                  key: const Key('dash-sensors'),
                  onPressed: onShowSensors,
                  icon: const Icon(Icons.thermostat),
                  label: Text(vTexts.dashSeeSensors),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Température et humidité dehors, d'après la dernière mesure de la météo.
class _OutsideCard extends StatelessWidget {
  const _OutsideCard({required this.weather});

  final WeatherController? weather;

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vTheme = Theme.of(pContext).textTheme;
    final vUnits = UnitsScope.of(pContext);
    final vWeather = weather;
    final vLast = vWeather == null || vWeather.readings.isEmpty ? null : vWeather.readings.last;

    return Card(
      key: const Key('dash-outside'),
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(vTexts.dashOutsideTitle, style: vTheme.titleMedium),
            const SizedBox(height: 8),
            if (vWeather == null || !vWeather.enabled)
              Text(vTexts.dashWeatherOff)
            else if (vLast == null)
              Text(vTexts.weatherNone)
            else
              Text(
                '${vUnits.temp(vLast.temp)} · ${vLast.humidity.round()} %',
                style: vTheme.headlineMedium,
              ),
          ],
        ),
      ),
    );
  }
}
