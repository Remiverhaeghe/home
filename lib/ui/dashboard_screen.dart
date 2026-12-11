import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/dashboard_prefs.dart';
import '../logic/day_advice.dart';
import '../logic/site_budget.dart';
import '../logic/home_indicators.dart';
import '../logic/house.dart';
import '../logic/plan_devices.dart';
import '../logic/plan_scenes.dart';
import '../logic/home_status.dart';
import '../logic/home_tone.dart';
import '../logic/house_trend.dart';
import '../logic/reading.dart';
import '../logic/room_link.dart';
import '../logic/house_plan.dart';
import '../logic/plan_badges.dart';
import '../logic/relay.dart';
import '../logic/relay_state.dart';
import '../logic/sensor_drift.dart';
import '../state/ac_controller.dart';
import '../state/dashboard_prefs_controller.dart';
import '../state/house_controller.dart';
import '../state/house_plan_controller.dart';
import '../state/pellet_controller.dart';
import '../state/plan_devices.dart';
import '../state/plan_controller.dart';
import '../state/site_budget_controller.dart';
import '../state/sensors_controller.dart';
import '../state/weather_controller.dart';
import 'dashboard_ac_block.dart';
import 'dashboard_advice_block.dart';
import 'dashboard_extra_blocks.dart';
import 'dashboard_options_sheet.dart';
import 'dashboard_status_blocks.dart';
import 'dashboard_outside_card.dart';
import 'dashboard_plan_block.dart';
import 'dashboard_favorites_block.dart';
import 'dashboard_quick_block.dart';
import 'dashboard_running_block.dart';
import 'dashboard_saint_card.dart';
import 'dashboard_sun_card.dart';
import 'dashboard_today_card.dart';
import 'home_indicators_strip.dart';
import 'units_scope.dart';
import 'dashboard_title.dart';
import 'home_tint.dart';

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
    this.houseController,
    this.weatherController,
    this.pelletController,
    this.acController,
    this.budget,
    this.planController,
    this.onAllOff,
    this.onScene,
    this.deviceInfos,
    this.commands,
    this.devicesLive,
    this.housePlan,
    this.onOpenPlan,
    this.onSearch,
    this.roomLinks,
    this.prefs,
    this.clock = DateTime.now,
  });

  final SensorsController controller;
  final HouseController? houseController;
  final WeatherController? weatherController;
  final PelletController? pelletController;
  final AcController? acController;
  final SiteBudgetController? budget;
  final HousePlanController? housePlan;
  final PlanController? planController;

  /// Éteint les clims et le poêle en marche (actions rapides) ; renvoie les commandes échouées.
  final Future<int> Function()? onAllOff;

  /// Joue la scène d'une pièce (actions rapides) ; renvoie les commandes échouées.
  final Future<int> Function(String pRoom, PlanScene pScene)? onScene;

  /// Appareils avec leur dernier état connu, et commandes pour régler leur consigne (« En marche »).
  final List<PlanDeviceInfo> Function()? deviceInfos;
  final PlanCommands? commands;

  /// Ce qui fait changer cette liste (Onecta, relais) en plus des contrôleurs déjà écoutés.
  final Listenable? devicesLive;

  /// Ouvre le plan complet de la maison, depuis le bloc du plan.
  final void Function(BuildContext pContext)? onOpenPlan;

  /// Ouvre la recherche (pièces, capteurs, écrans) ; sans elle, pas de loupe.
  final void Function(BuildContext pContext)? onSearch;

  /// Pièce demandée depuis l'accueil, ouverte par l'écran des capteurs.
  final ValueNotifier<RoomRequest?>? roomLinks;

  /// Choix des blocs ; sans lui, tous les blocs dans l'ordre de départ.
  final DashboardPrefsController? prefs;
  final DateTime Function() clock;

  /// « À surveiller » disparaît quand aucune alerte n'est en cours, « Conseils » sans rien à conseiller.
  bool _hidden(DashBlock pBlock) => switch (pBlock) {
    DashBlock.attention => dashboardAlerts(
      controller.sensors,
      houseController?.house ?? const House(),
      clock(),
    ).isEmpty,
    DashBlock.advice => _advice().isEmpty,
    DashBlock.favorites => prefs?.prefs.favorites.isEmpty ?? true,
    _ => false,
  };

  /// État de la maison : alertes, clims, poêle, plage de températures. Le bandeau l'affiche et le
  /// fond de l'accueil s'en teinte.
  HomeStatus _status() => homeStatus(
    pSensors: controller.sensors,
    pHouse: houseController?.house ?? const House(),
    pNow: clock(),
    pClimsOn: [
      for (final vControl in (acController?.controls ?? const {}).values)
        if (vControl?.power ?? false) vControl,
    ].length,
    pStoveOn: pelletController?.state?.isOn,
  );

  List<DayAdvice> _advice() => dayAdvice(
    pForecast: weatherController?.forecast ?? const [],
    pArchive: weatherController?.readings ?? const [],
    pNow: clock(),
  );

  /// Noms des boutons Velux estimés ouverts, avec une position sûre ou déduite de peu d'ordres.
  Set<String> _openVelux() {
    final vRelays = commands?.relays;
    if (vRelays == null) {
      return {};
    }

    return {
      for (final vButton in vRelays.buttons)
        if (vButton.kind == RelayKind.velux)
          if (vRelays.estimateOf(vButton) case final RelayEstimate vEstimate)
            if (vEstimate.position == RelayPosition.open &&
                vEstimate.confidence != RelayConfidence.doubtful)
              vButton.name,
    };
  }

  Widget _block(DashBlock pBlock, BuildContext pContext, AppLocalizations pTexts) {
    final vHouse = houseController?.house ?? const House();

    return switch (pBlock) {
      DashBlock.today => DashboardTodayCard(
        weather: weatherController,
        sensors: controller.sensors,
        house: vHouse,
        clock: clock,
      ),
      DashBlock.weather => DashboardOutsideCard(
        weather: weatherController,
        sensors: controller.sensors,
        house: vHouse,
        now: clock(),
      ),
      DashBlock.sun => DashboardSunCard(
        location: vHouse.location,
        clock: clock,
        conditions: weatherController?.conditions,
      ),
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
      DashBlock.attention => DashboardAlertsBlock(
        attention: true,
        sensors: controller.sensors,
        house: vHouse,
        now: clock(),
      ),
      DashBlock.advice => DashboardAdviceBlock(advice: _advice()),
      DashBlock.heating => DashboardHeatingBlock(state: pelletController?.state),
      DashBlock.budget => DashboardBudgetBlock(data: budget?.data ?? const SiteBudgetData()),
      DashBlock.rooms => DashboardRoomsBlock(
        sensors: controller.sensors,
        house: vHouse,
        links: roomLinks,
      ),
      DashBlock.curves => DashboardCurvesBlock(sensors: controller.sensors, house: vHouse),
      DashBlock.status => DashboardStatusStrip(status: _status()),
      DashBlock.cold => DashboardColdBlock(
        rooms: coldRooms(
          pSensors: controller.sensors,
          pHouse: vHouse,
          pNow: clock(),
          pOutdoor: weatherController?.readings ?? const [],
        ),
        links: roomLinks,
      ),
      DashBlock.plan => DashboardPlanBlock(
        plan: housePlan,
        sensors: controller.sensors,
        house: vHouse,
        onOpen: onOpenPlan,
        infos: deviceInfos?.call() ?? const [],
        badges: withVeluxRain(
          planBadges(
            pAlerts: dashboardAlerts(controller.sensors, vHouse, clock()),
            pRooms: sensorRooms(vHouse),
            pPlanRooms: [
              for (final vRoom in housePlan?.plan.rooms ?? const <PlanRoom>[]) vRoom.name,
            ],
          ),
          veluxRainRooms(
            pPlan: housePlan?.plan ?? const HousePlan(),
            pOpenVelux: _openVelux(),
            pRaining: isRaining(weatherController?.conditions),
          ),
        ),
      ),
      DashBlock.favorites => DashboardFavoritesBlock(
        favorites: prefs?.prefs.favorites ?? const [],
        infos: deviceInfos?.call() ?? const [],
        commands: commands ?? const PlanCommands(),
        sensors: controller.sensors,
        house: vHouse,
        now: clock(),
        links: roomLinks,
      ),
      DashBlock.quick => DashboardQuickBlock(
        clock: clock,
        plan: planController,
        pellet: pelletController,
        housePlan: housePlan,
        onAllOff: onAllOff,
        onScene: onScene,
      ),
      DashBlock.running => DashboardRunningBlock(
        infos: deviceInfos?.call() ?? const [],
        canAdjust: commands?.canSetpoint,
        stepOf: commands?.stepOf,
        onSetpoint: commands == null ? null : (pInfo, pValue) => commands!.setpoint(pInfo, pValue),
        canTurnOn: commands == null
            ? null
            : (pInfo) => commands!.canPower(pInfo) && commands!.canSetpoint(pInfo),
        onTurnOn: commands == null ? null : (pInfo, pValue) => commands!.turnOn(pInfo, pValue),
      ),
      DashBlock.ac => DashboardAcBlock(
        units: acController?.units ?? const [],
        controls: acController?.controls ?? const {},
      ),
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
          if (onSearch != null)
            IconButton(
              key: const Key('dash-search'),
              tooltip: vTexts.searchHint,
              icon: const Icon(Icons.search),
              onPressed: () => onSearch!(pContext),
            ),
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
          ?acController,
          ?budget,
          ?devicesLive,
          ?vPrefs,
        ]),
        builder: (pContext, _) {
          final vShown = vPrefs?.prefs.shown ?? const DashboardPrefs().shown;

          return ColoredBox(
            key: const Key('dash-background'),
            color: homeBackground(Theme.of(pContext).colorScheme, homeTone(_status())),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (vShown.isEmpty)
                  Text(vTexts.dashNothing, key: const Key('dash-nothing'))
                else
                  for (final vBlock in vShown)
                    if (!_hidden(vBlock)) ...[
                      _block(vBlock, pContext, vTexts),
                      const SizedBox(height: 16),
                    ],
              ],
            ),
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
    final vUnits = UnitsScope.of(pContext);
    final vTrend = houseWeekTrend(sensors, house, now);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DashboardTitle(icon: Icons.home_outlined, text: vTexts.dashInsideTitle),
        if (sensors.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Text(vTexts.dashEmpty, key: const Key('dash-empty')),
          )
        else
          HomeIndicatorsStrip(
            values: indicatorValues(dashboardIndicators, sensors, house, now, pForecast: forecast),
          ),
        if (vTrend != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              vTrend.delta == null
                  ? vTexts.dashTrend(vUnits.temp(vTrend.temp!))
                  : vTexts.dashTrendDelta(vUnits.temp(vTrend.temp!), vUnits.delta(vTrend.delta!)),
              key: const Key('dash-trend'),
            ),
          ),
      ],
    );
  }
}
