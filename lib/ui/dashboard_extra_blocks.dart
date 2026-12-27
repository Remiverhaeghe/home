import 'dart:async';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/alerts.dart';
import '../logic/clim_fallback.dart';
import '../logic/house.dart';
import '../logic/low_battery.dart';
import '../logic/pellet.dart';
import '../logic/place_label.dart';
import '../logic/reading.dart';
import '../logic/room_light.dart';
import '../logic/room_link.dart';
import '../logic/rooms.dart';
import '../logic/sensor_drift.dart';
import '../logic/site_budget.dart';
import '../logic/tp357.dart' show Tp357Battery;
import '../logic/trend.dart';
import 'room_icons_scope.dart';
import '../storage/background_files.dart';
import '../storage/gateway_store.dart';
import 'alert_icons.dart';
import 'battery_icon.dart';
import 'dashboard_title.dart';
import 'sparkline.dart';
import 'theme.dart';
import 'units_scope.dart';

Card _card(
  Key pKey,
  IconData pIcon,
  String pTitle,
  BuildContext pContext,
  List<Widget> pChildren,
) => Card(
  key: pKey,
  margin: EdgeInsets.zero,
  child: Padding(
    padding: const EdgeInsets.all(16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DashboardTitle(icon: pIcon, text: pTitle),
        const SizedBox(height: 8),
        ...pChildren,
      ],
    ),
  ),
);

/// Alertes du moment, les plus graves d'abord.
List<SensorAlert> dashboardAlerts(List<Sensor> pSensors, House pHouse, DateTime pNow) {
  String? labelOf(String pName) {
    final vSensor = pSensors.firstWhere((pSensor) => pSensor.name == pName);
    final vRoom = pHouse.placeOf(pName).room.trim();

    return vRoom.isEmpty ? vSensor.label : placeLabel(vRoom, vSensor.title);
  }

  final rAlerts = evaluateAlerts(
    pSensors,
    pNow,
    pOutdoor: {
      for (final vSensor in pSensors)
        if (pHouse.placeOf(vSensor.name).outdoor) vSensor.name,
    },
    pRooms: sensorRooms(pHouse),
  ).map((pAlert) => pAlert.withLabel(labelOf(pAlert.sensorName))).toList();
  rAlerts.sort((pA, pB) => alertLevel(pB.kind).index.compareTo(alertLevel(pA.kind).index));

  return rAlerts;
}

/// Alertes du moment, calculées sur les derniers relevés (gel, humidité, capteur muet, aération…).
/// Dans la version « À surveiller », les piles annoncées faibles s'ajoutent aux alertes.
class DashboardAlertsBlock extends StatefulWidget {
  const DashboardAlertsBlock({
    super.key,
    required this.sensors,
    required this.house,
    required this.now,
    this.attention = false,
    this.files,
  });

  final List<Sensor> sensors;
  final House house;
  final DateTime now;

  /// Version « À surveiller » : graves d'abord, repérées par une pastille, et rien du tout quand
  /// tout va bien.
  final bool attention;

  /// Fichiers du service d'arrière-plan, où se lit le palier de pile annoncé par chaque capteur.
  final BackgroundFiles? files;

  @override
  State<DashboardAlertsBlock> createState() => _DashboardAlertsBlockState();
}

class _DashboardAlertsBlockState extends State<DashboardAlertsBlock> {
  /// Capteurs dont la pile est annoncée faible ; la dernière valeur reste affichée pendant une
  /// relecture, pour que le bloc ne clignote pas.
  List<String> _lowBatteries = const [];

  /// La passerelle de la maison n'entendait aucun capteur à la dernière reprise.
  var _gatewaySilent = false;

  @override
  void initState() {
    super.initState();
    unawaited(_loadBatteries());
  }

  @override
  void didUpdateWidget(DashboardAlertsBlock pOld) {
    super.didUpdateWidget(pOld);
    if (pOld.now != widget.now) {
      unawaited(_loadBatteries());
    }
  }

  Future<void> _loadBatteries() async {
    final vFiles = widget.files;
    if (!widget.attention || vFiles == null) {
      return;
    }
    try {
      final vSilent = (await FileGatewayStore.inFolder(vFiles.folder).load()).isSilent;
      if (mounted && vSilent != _gatewaySilent) {
        setState(() => _gatewaySilent = vSilent);
      }
    } on Object {
      // La passerelle est un plus : sans fichier lisible, rien n'est signalé.
    }
    try {
      final vLow = lowBatterySensors(await vFiles.loadBatteries(), [
        for (final vSensor in widget.sensors) vSensor.name,
      ], widget.now);
      if (mounted && !listEquals(vLow, _lowBatteries)) {
        setState(() => _lowBatteries = vLow);
      }
    } on Object {
      // La pile est un plus : sans fichier lisible, le bloc montre les alertes seules.
    }
  }

  Color _color(BuildContext pContext, SensorAlert pAlert) {
    final vScheme = Theme.of(pContext).colorScheme;

    return switch (alertLevel(pAlert.kind)) {
      AlertLevel.critical => vScheme.error,
      AlertLevel.important => vScheme.tertiary,
      AlertLevel.info => vScheme.outline,
    };
  }

  /// Nom du capteur avec sa pièce, comme dans les alertes.
  String _nameOf(String pName) {
    final vSensor = widget.sensors.firstWhere((pSensor) => pSensor.name == pName);
    final vRoom = widget.house.placeOf(pName).room.trim();

    return vRoom.isEmpty ? (vSensor.label ?? vSensor.title) : placeLabel(vRoom, vSensor.title);
  }

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vAlerts = dashboardAlerts(widget.sensors, widget.house, widget.now);
    final vAttention = widget.attention;
    final vLow = vAttention ? _lowBatteries : const <String>[];
    final vSilent = vAttention && _gatewaySilent;
    if (vAttention && vAlerts.isEmpty && vLow.isEmpty && !vSilent) {
      return const SizedBox.shrink(key: Key('dash-attention-none'));
    }

    return _card(
      Key(vAttention ? 'dash-attention' : 'dash-alerts'),
      vAttention ? Icons.warning_amber : Icons.notifications_outlined,
      vAttention ? vTexts.dashAttentionTitle : vTexts.dashAlertsTitle,
      pContext,
      [
        if (vAlerts.isEmpty && vLow.isEmpty && !vSilent)
          Text(vTexts.dashAlertsNone, key: const Key('dash-alerts-none'))
        else ...[
          if (vSilent)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(
                children: [
                  Icon(
                    Icons.router_outlined,
                    size: 18,
                    color: Theme.of(pContext).colorScheme.error,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(vTexts.dashGatewaySilent, key: const Key('dash-gateway-silent')),
                  ),
                ],
              ),
            ),
          for (final vAlert in vAlerts)
            vAttention
                ? Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Row(
                      children: [
                        Icon(alertKindIcon(vAlert.kind), size: 18, color: _color(pContext, vAlert)),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            alertSummary([vAlert], pUnits: UnitsScope.of(pContext)),
                            key: Key('dash-alert-${vAlert.key}'),
                          ),
                        ),
                      ],
                    ),
                  )
                : Text(
                    alertSummary([vAlert], pUnits: UnitsScope.of(pContext)),
                    key: Key('dash-alert-${vAlert.key}'),
                  ),
          for (final vName in vLow)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(
                children: [
                  const BatteryIcon(level: Tp357Battery.low, size: 14),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      vTexts.dashLowBattery(_nameOf(vName)),
                      key: Key('dash-battery-$vName'),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ],
    );
  }
}

/// État du poêle : allumé ou éteint, température de la pièce et consigne.
class DashboardHeatingBlock extends StatelessWidget {
  const DashboardHeatingBlock({super.key, required this.state});

  final PelletState? state;

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vUnits = UnitsScope.of(pContext);
    final vState = state;

    return _card(
      const Key('dash-heating'),
      Icons.local_fire_department,
      vTexts.dashHeatingTitle,
      pContext,
      [
        if (vState == null)
          Text(vTexts.dashHeatingNone)
        else
          Text(
            vState.isOn
                ? vTexts.dashHeatingOn(vUnits.temp(vState.roomC), vUnits.temp(vState.targetC))
                : vTexts.dashHeatingOff(vUnits.temp(vState.roomC)),
            key: Key(vState.isOn ? 'dash-stove-on' : 'dash-stove-off'),
          ),
      ],
    );
  }
}

/// Dépensé et reste du budget prévu du chantier de la maison.
class DashboardBudgetBlock extends StatelessWidget {
  const DashboardBudgetBlock({super.key, required this.data});

  final SiteBudgetData data;

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vMoney = NumberFormat('0.00', Localizations.localeOf(pContext).toString());
    final vBudget = houseBudget(data);
    final vLeft = vBudget?.remaining;

    return _card(const Key('dash-budget'), Icons.euro, vTexts.dashBudgetTitle, pContext, [
      if (vBudget == null)
        Text(vTexts.dashBudgetNone)
      else if (vLeft == null)
        Text(vTexts.dashBudgetSpent(vMoney.format(vBudget.spent)))
      else if (vLeft >= 0)
        Text(
          vTexts.dashBudgetLeft(
            vMoney.format(vBudget.spent),
            vMoney.format(vBudget.planned),
            vMoney.format(vLeft),
          ),
        )
      else
        Text(
          vTexts.dashBudgetOver(
            vMoney.format(vBudget.spent),
            vMoney.format(vBudget.planned),
            vMoney.format(-vLeft),
          ),
        ),
    ]);
  }
}

/// Le feu d'une pièce : une forme et une couleur par niveau, pour se lire sans la couleur ; gris
/// et en pause quand tous ses capteurs sont figés sur un vieux relevé.
Widget _lightIcon(
  AppLocalizations pTexts,
  RoomStatus pRoom,
  DateTime? pNow,
  List<Sensor> pSensors,
) {
  final vSensors = [
    for (final vSensor in pSensors)
      if (pRoom.sensors.contains(vSensor.name)) vSensor,
  ];
  if (pNow != null && vSensors.isNotEmpty && vSensors.every((pSensor) => isFrozen(pSensor, pNow))) {
    return Icon(
      Icons.pause_circle_outline,
      key: Key('dash-room-light-${pRoom.room}'),
      size: 18,
      color: Colors.grey,
      semanticLabel: pTexts.roomLightFrozen,
    );
  }

  return switch (roomLight(pRoom)) {
    RoomLight.good => Icon(
      Icons.check_circle,
      key: Key('dash-room-light-${pRoom.room}'),
      size: 18,
      color: const Color(0xFF2E9E5B),
      semanticLabel: pTexts.roomLightGood,
    ),
    RoomLight.watch => Icon(
      Icons.error,
      key: Key('dash-room-light-${pRoom.room}'),
      size: 18,
      color: const Color(0xFFE0A100),
      semanticLabel: pTexts.roomLightWatch,
    ),
    RoomLight.bad => Icon(
      Icons.cancel,
      key: Key('dash-room-light-${pRoom.room}'),
      size: 18,
      color: const Color(0xFFD64545),
      semanticLabel: pTexts.roomLightBad,
    ),
  };
}

/// Une pastille par pièce avec son feu et sa température ; toucher ouvre la fiche de la pièce.
class DashboardRoomsBlock extends StatelessWidget {
  const DashboardRoomsBlock({
    super.key,
    required this.sensors,
    required this.house,
    required this.links,
    this.now,
  });

  final List<Sensor> sensors;
  final House house;

  /// Heure de référence : donnée, une pièce dont tous les capteurs sont figés le dit.
  final DateTime? now;

  /// Reçoit la pièce demandée ; l'écran des capteurs ouvre la fiche par-dessus l'accueil.
  final ValueNotifier<RoomRequest?>? links;

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vUnits = UnitsScope.of(pContext);
    final vRooms = roomStatuses(sensors, house);

    return _card(
      const Key('dash-rooms'),
      Icons.meeting_room_outlined,
      vTexts.dashRoomsTitle,
      pContext,
      [
        if (vRooms.isEmpty)
          Text(vTexts.dashRoomsNone)
        else
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final vRoom in vRooms)
                ActionChip(
                  key: Key('dash-room-${vRoom.room}'),
                  avatar: RoomIcon(vRoom.room, size: 18),
                  label: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _lightIcon(vTexts, vRoom, now, sensors),
                      const SizedBox(width: 6),
                      Flexible(child: Text('${vRoom.room} · ${vUnits.temp(vRoom.temp)}')),
                    ],
                  ),
                  onPressed: links == null ? null : () => links!.value = RoomRequest(vRoom.room),
                ),
            ],
          ),
      ],
    );
  }
}

/// Une miniature de courbe par capteur de l'intérieur, sur le dernier jour, avec la température
/// du moment. Les capteurs rangés dehors sont laissés à la météo.
class DashboardCurvesBlock extends StatelessWidget {
  const DashboardCurvesBlock({super.key, required this.sensors, required this.house});

  final List<Sensor> sensors;
  final House house;

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vUnits = UnitsScope.of(pContext);
    final vColors = HomeColors.of(pContext);
    final vShown = [
      for (final vSensor in sensors)
        if (vSensor.last != null && !house.placeOf(vSensor.name).outdoor) vSensor,
    ];

    return _card(const Key('dash-curves'), Icons.show_chart, vTexts.dashCurvesTitle, pContext, [
      if (vShown.isEmpty)
        Text(vTexts.dashCurvesNone, key: const Key('dash-curves-none'))
      else
        for (final vSensor in vShown)
          Padding(
            key: Key('dash-curve-${vSensor.name}'),
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                Expanded(
                  flex: 2,
                  child: Text(vSensor.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
                Expanded(
                  flex: 3,
                  child: Sparkline(
                    values: recentTemps(vSensor.readings),
                    color: vColors.temperature,
                    height: 28,
                  ),
                ),
                const SizedBox(width: 12),
                Text(vUnits.temp(vSensor.last!.temp)),
              ],
            ),
          ),
    ]);
  }
}
