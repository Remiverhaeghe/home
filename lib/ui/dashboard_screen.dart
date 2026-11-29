import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/dashboard_prefs.dart';
import '../logic/site_budget.dart';
import '../logic/home_indicators.dart';
import '../logic/house.dart';
import '../logic/reading.dart';
import '../logic/room_link.dart';
import '../state/dashboard_prefs_controller.dart';
import '../state/house_controller.dart';
import '../state/pellet_controller.dart';
import '../state/site_budget_controller.dart';
import '../state/sensors_controller.dart';
import '../state/weather_controller.dart';
import 'dashboard_extra_blocks.dart';
import 'dashboard_options_sheet.dart';
import 'dashboard_saint_card.dart';
import 'dashboard_sun_card.dart';
import 'home_indicators_strip.dart';
import 'units_scope.dart';

/// Indicateurs montrés à l'accueil : le moyen, les extrêmes et l'humidité.
const dashboardIndicators = [
  HomeIndicator.average,
  HomeIndicator.coldest,
  HomeIndicator.warmest,
  HomeIndicator.mostHumid,
];

/// Page d'accueil : les blocs choisis (météo dehors, soleil, saint du jour, chiffres de la maison)
/// dans l'ordre voulu, et l'accès aux capteurs.
class DashboardScreen extends StatelessWidget {
  const DashboardScreen({
    super.key,
    required this.controller,
    required this.onShowSensors,
    this.houseController,
    this.weatherController,
    this.pelletController,
    this.budget,
    this.roomLinks,
    this.prefs,
    this.clock = DateTime.now,
  });

  final SensorsController controller;
  final HouseController? houseController;
  final WeatherController? weatherController;
  final PelletController? pelletController;
  final SiteBudgetController? budget;

  /// Pièce demandée depuis l'accueil, ouverte par l'écran des capteurs.
  final ValueNotifier<RoomRequest?>? roomLinks;

  /// Choix des blocs ; sans lui, tous les blocs dans l'ordre de départ.
  final DashboardPrefsController? prefs;
  final VoidCallback onShowSensors;
  final DateTime Function() clock;

  Widget _block(DashBlock pBlock, BuildContext pContext, AppLocalizations pTexts) {
    final vHouse = houseController?.house ?? const House();

    return switch (pBlock) {
      DashBlock.weather => _OutsideCard(weather: weatherController),
      DashBlock.sun => DashboardSunCard(location: vHouse.location, clock: clock),
      DashBlock.saint => DashboardSaintCard(day: clock()),
      DashBlock.house => _HouseBlock(
        sensors: controller.sensors,
        house: vHouse,
        forecast: weatherController?.forecast ?? const [],
        now: clock(),
      ),
      DashBlock.alerts => DashboardAlertsBlock(
        sensors: controller.sensors,
        house: vHouse,
        now: clock(),
      ),
      DashBlock.heating => DashboardHeatingBlock(state: pelletController?.state),
      DashBlock.budget => DashboardBudgetBlock(data: budget?.data ?? const SiteBudgetData()),
      DashBlock.rooms => DashboardRoomsBlock(
        sensors: controller.sensors,
        house: vHouse,
        links: roomLinks,
      ),
      DashBlock.curves => DashboardCurvesBlock(sensors: controller.sensors, house: vHouse),
    };
  }

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vPrefs = prefs;

    return Scaffold(
      appBar: AppBar(
        title: Text(vTexts.dashTitle),
        actions: [
          if (vPrefs != null)
            IconButton(
              key: const Key('dash-options'),
              tooltip: vTexts.dashOptionsOpen,
              icon: const Icon(Icons.tune),
              onPressed: () => showModalBottomSheet<void>(
                context: pContext,
                isScrollControlled: true,
                builder: (_) => DashboardOptionsSheet(controller: vPrefs),
              ),
            ),
        ],
      ),
      body: ListenableBuilder(
        listenable: Listenable.merge([
          controller,
          ?houseController,
          ?weatherController,
          ?pelletController,
          ?budget,
          ?vPrefs,
        ]),
        builder: (pContext, _) {
          final vShown = vPrefs?.prefs.shown ?? const DashboardPrefs().shown;

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (vShown.isEmpty)
                Text(vTexts.dashNothing, key: const Key('dash-nothing'))
              else
                for (final vBlock in vShown) ...[
                  _block(vBlock, pContext, vTexts),
                  const SizedBox(height: 16),
                ],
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

/// Les chiffres de la maison : moyenne, plus froide, plus chaude, humidité.
class _HouseBlock extends StatelessWidget {
  const _HouseBlock({
    required this.sensors,
    required this.house,
    required this.forecast,
    required this.now,
  });

  final List<Sensor> sensors;
  final House house;
  final List<Reading> forecast;
  final DateTime now;

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(vTexts.dashInsideTitle, style: Theme.of(pContext).textTheme.titleMedium),
        if (sensors.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Text(vTexts.dashEmpty, key: const Key('dash-empty')),
          )
        else
          HomeIndicatorsStrip(
            values: indicatorValues(dashboardIndicators, sensors, house, now, pForecast: forecast),
          ),
      ],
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
