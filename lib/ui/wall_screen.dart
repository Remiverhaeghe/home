import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/alerts.dart';
import '../logic/house.dart';
import '../logic/plan_devices.dart';
import '../logic/room_day_dial.dart';
import '../logic/rooms.dart';
import '../logic/wall_modes.dart';
import '../logic/wall_tiles.dart';
import '../state/ac_controller.dart';
import '../state/house_plan_controller.dart';
import '../state/sensors_controller.dart';
import 'debounced_setpoint.dart';
import 'dashboard_plan_block.dart';
import 'rooms_day_strip.dart';
import 'theme.dart';
import 'wall_display.dart';
import 'units_scope.dart';

/// Intervalle entre deux lectures des climatisations tant que l'affichage mural est ouvert.
const wallRefresh = Duration(seconds: 30);

/// Tablette accrochée au mur : l'heure, et une grosse tuile par pièce avec ses commandes.
class WallScreen extends StatefulWidget {
  const WallScreen({
    super.key,
    required this.sensors,
    required this.ac,
    required this.display,
    this.running,
    this.live,
    this.plan,
    this.house = const House(),
    this.clock = DateTime.now,
  });

  final SensorsController sensors;
  final AcController ac;
  final WallDisplay display;

  /// Appareils connus avec leur état (clims locales et Onecta, poêle) ; sans lui, pas de bandeau
  /// « En marche ».
  final List<PlanDeviceInfo> Function()? running;

  /// Ce qui fait changer cette liste en plus des capteurs et des clims locales (Onecta, poêle).
  final Listenable? live;

  /// Plan de la maison : quand il est dessiné, un bouton remplace les tuiles par le plan en grand,
  /// chaque pièce colorée par sa température.
  final HousePlanController? plan;
  final House house;

  /// Heure courante ; remplacée dans les tests.
  final DateTime Function() clock;

  @override
  State<WallScreen> createState() => _WallScreenState();
}

class _WallScreenState extends State<WallScreen> {
  Timer? _timer;
  var _showPlan = false;

  @override
  void initState() {
    super.initState();
    unawaited(widget.display.enter());
    unawaited(widget.ac.refresh());
    _timer = Timer.periodic(wallRefresh, (_) {
      unawaited(widget.ac.refresh());
      setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    unawaited(widget.display.leave());
    super.dispose();
  }

  Future<void> _command(Future<bool> Function() pSend) async {
    // La commande part d'abord : en quittant l'écran juste après un appui, le contexte est déjà
    // détruit au moment où la consigne en attente part.
    if (!await pSend() && mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(AppLocalizations.of(context).acCommandFailed)));
    }
  }

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vTheme = Theme.of(pContext).textTheme;
    final vLocale = Localizations.localeOf(pContext).toString();
    final vNow = widget.clock();
    final vNight = isWallNight(vNow);

    return Scaffold(
      backgroundColor: vNight ? Colors.black : null,
      body: Opacity(
        opacity: vNight ? 0.5 : 1,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(UnitsScope.of(pContext).time(vNow), style: vTheme.displayMedium),
                    const SizedBox(width: 20),
                    Expanded(
                      child: Text(
                        DateFormat.MMMMEEEEd(vLocale).format(vNow),
                        style: vTheme.titleLarge,
                      ),
                    ),
                    if (widget.plan != null && !widget.plan!.plan.isEmpty)
                      IconButton.filledTonal(
                        key: const Key('wall-plan-toggle'),
                        tooltip: _showPlan ? vTexts.wallShowTiles : vTexts.wallShowPlan,
                        iconSize: 32,
                        icon: Icon(_showPlan ? Icons.grid_view : Icons.map_outlined),
                        onPressed: () => setState(() => _showPlan = !_showPlan),
                      ),
                    if (widget.plan != null && !widget.plan!.plan.isEmpty) const SizedBox(width: 8),
                    IconButton.filledTonal(
                      tooltip: vTexts.wallClose,
                      iconSize: 32,
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.pop(pContext),
                    ),
                  ],
                ),
                _AlertBanner(sensors: widget.sensors, now: vNow),
                const SizedBox(height: 12),
                Expanded(
                  child: _showPlan && widget.plan != null
                      ? ListenableBuilder(
                          listenable: Listenable.merge([widget.sensors, widget.ac, ?widget.live]),
                          builder: (pContext, _) => SingleChildScrollView(
                            child: Column(
                              children: [
                                DashboardPlanBlock(
                                  plan: widget.plan,
                                  sensors: widget.sensors.sensors,
                                  house: widget.house,
                                  onOpen: null,
                                  infos: widget.running?.call() ?? const [],
                                  height: 520,
                                ),
                                const SizedBox(height: 12),
                                RoomsDayStrip(
                                  days: roomsDay(
                                    roomStatuses(
                                      widget.sensors.live(widget.house, widget.clock()).sensors,
                                      widget.house,
                                    ),
                                    widget.sensors.live(widget.house, widget.clock()).sensors,
                                    widget.clock(),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                      : ListenableBuilder(
                          listenable: Listenable.merge([widget.sensors, widget.ac]),
                          builder: (pContext, _) {
                            final vTiles = buildWallTiles(
                              pSensors: widget.sensors.sensors,
                              pUnits: widget.ac.units,
                              pControls: widget.ac.controls,
                              pNow: widget.clock(),
                            );
                            if (vTiles.isEmpty) {
                              return Center(
                                child: Text(vTexts.wallEmpty, style: vTheme.titleLarge),
                              );
                            }

                            final vPages = wallPageCount(vTiles.length);
                            final vPage = wallPageAt(vTiles.length, widget.clock());
                            final vShown = wallPage(vTiles, vPage);

                            return Column(
                              children: [
                                Expanded(
                                  child: GridView.builder(
                                    gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                                      maxCrossAxisExtent: 420,
                                      mainAxisExtent: 300,
                                      mainAxisSpacing: 12,
                                      crossAxisSpacing: 12,
                                    ),
                                    itemCount: vShown.length,
                                    itemBuilder: (_, pIndex) => _WallTileCard(
                                      tile: vShown[pIndex],
                                      onPower: (pOn) => _command(
                                        () => widget.ac.setPower(vShown[pIndex].host!, pOn: pOn),
                                      ),
                                      onSetpoint: (pDegrees) => _command(
                                        () => widget.ac.setSetpoint(vShown[pIndex].host!, pDegrees),
                                      ),
                                    ),
                                  ),
                                ),
                                if (vPages > 1)
                                  Text(
                                    vTexts.wallPage(vPage + 1, vPages),
                                    key: const Key('wall-page'),
                                  ),
                              ],
                            );
                          },
                        ),
                ),
                if (widget.running != null)
                  ListenableBuilder(
                    listenable: Listenable.merge([widget.sensors, widget.ac, ?widget.live]),
                    builder: (pContext, _) => _RunningStrip(infos: widget.running!()),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Bandeau des appareils en marche, en bas de l'écran ; rien quand tout est éteint.
class _RunningStrip extends StatelessWidget {
  const _RunningStrip({required this.infos});

  final List<PlanDeviceInfo> infos;

  @override
  Widget build(BuildContext pContext) {
    final vRunning = runningHeaters(infos);
    if (vRunning.isEmpty) {
      return const SizedBox.shrink();
    }
    final vTexts = AppLocalizations.of(pContext);
    final vUnits = UnitsScope.of(pContext);

    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Text(
        vTexts.wallRunning(
          vRunning
              .map(
                (pInfo) => pInfo.target == null
                    ? pInfo.name
                    : '${pInfo.name} ${vUnits.temp(pInfo.target!)}',
              )
              .join(' · '),
        ),
        key: const Key('wall-running'),
        style: Theme.of(pContext).textTheme.titleMedium,
      ),
    );
  }
}

/// Bandeau des alertes en cours, en haut de l'écran ; rien quand tout va bien.
class _AlertBanner extends StatelessWidget {
  const _AlertBanner({required this.sensors, required this.now});

  final SensorsController sensors;
  final DateTime now;

  @override
  Widget build(BuildContext pContext) {
    final vAlerts = evaluateAlerts(sensors.sensors, now);
    if (vAlerts.isEmpty) {
      return const SizedBox.shrink();
    }
    final vColors = HomeColors.of(pContext);

    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        key: const Key('wall-alerts'),
        children: [
          Icon(Icons.warning_amber_outlined, color: vColors.warning),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              alertSummary(vAlerts, pUnits: UnitsScope.of(pContext)),
              style: Theme.of(pContext).textTheme.titleMedium?.copyWith(color: vColors.warning),
            ),
          ),
        ],
      ),
    );
  }
}

class _WallTileCard extends StatelessWidget {
  const _WallTileCard({required this.tile, required this.onPower, required this.onSetpoint});

  final WallTile tile;
  final ValueChanged<bool> onPower;
  final ValueChanged<double> onSetpoint;

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vTheme = Theme.of(pContext).textTheme;
    final vColors = HomeColors.of(pContext);
    final vNumber = NumberFormat('0.0', Localizations.localeOf(pContext).toString());
    final vUnits = UnitsScope.of(pContext);
    final vReading = tile.reading;
    final vControl = tile.control;
    final vSetpoint = vControl?.setpointDegrees;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(tile.name, style: vTheme.titleLarge, maxLines: 1, overflow: TextOverflow.ellipsis),
            const SizedBox(height: 4),
            if (vReading == null)
              Text(vTexts.noReading)
            else
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      vTexts.temperatureValue(vUnits.temp(vReading.temp)),
                      style: vTheme.displayMedium?.copyWith(color: vColors.temperature),
                    ),
                    const SizedBox(width: 16),
                    Text(
                      vTexts.humidityValue(vNumber.format(vReading.humidity)),
                      style: vTheme.headlineMedium?.copyWith(color: vColors.humidity),
                    ),
                  ],
                ),
              ),
            if (tile.stale) Text(vTexts.wallStale, style: TextStyle(color: vColors.warning)),
            const Spacer(),
            switch (tile.ac) {
              WallAc.none => const SizedBox.shrink(),
              WallAc.loading => const LinearProgressIndicator(),
              WallAc.unreachable => Text(
                vTexts.acUnreachable,
                style: TextStyle(color: vColors.warning),
              ),
              WallAc.ready => FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    FilledButton.tonalIcon(
                      style: FilledButton.styleFrom(minimumSize: const Size(0, 64)),
                      icon: const Icon(Icons.power_settings_new),
                      label: Text(vControl!.power ? vTexts.wallTurnOff : vTexts.wallTurnOn),
                      onPressed: () => onPower(!vControl.power),
                    ),
                    const SizedBox(width: 16),
                    if (vSetpoint != null)
                      DebouncedSetpoint(
                        value: vSetpoint,
                        onSend: onSetpoint,
                        builder: (pRow, pShown, pLower, pRaise) => Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton.filledTonal(
                              tooltip: vTexts.acLower,
                              iconSize: 32,
                              constraints: const BoxConstraints.tightFor(width: 64, height: 64),
                              icon: const Icon(Icons.remove),
                              onPressed: pLower,
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 10),
                              child: Text(
                                vTexts.temperatureValue(vUnits.temp(pShown)),
                                style: vTheme.headlineSmall?.copyWith(color: vColors.temperature),
                              ),
                            ),
                            IconButton.filledTonal(
                              tooltip: vTexts.acRaise,
                              iconSize: 32,
                              constraints: const BoxConstraints.tightFor(width: 64, height: 64),
                              icon: const Icon(Icons.add),
                              onPressed: pRaise,
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            },
          ],
        ),
      ),
    );
  }
}
