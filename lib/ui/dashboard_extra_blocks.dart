import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/alerts.dart';
import '../logic/house.dart';
import '../logic/pellet.dart';
import '../logic/reading.dart';
import '../logic/room_link.dart';
import '../logic/rooms.dart';
import '../logic/sensor_drift.dart';
import '../logic/site_budget.dart';
import '../logic/trend.dart';
import 'room_icons_scope.dart';
import 'sparkline.dart';
import 'theme.dart';
import 'units_scope.dart';

Card _card(Key pKey, String pTitle, BuildContext pContext, List<Widget> pChildren) => Card(
  key: pKey,
  margin: EdgeInsets.zero,
  child: Padding(
    padding: const EdgeInsets.all(16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(pTitle, style: Theme.of(pContext).textTheme.titleMedium),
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

    return vRoom.isEmpty ? vSensor.label : '$vRoom (${vSensor.title})';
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
class DashboardAlertsBlock extends StatelessWidget {
  const DashboardAlertsBlock({
    super.key,
    required this.sensors,
    required this.house,
    required this.now,
    this.attention = false,
  });

  final List<Sensor> sensors;
  final House house;
  final DateTime now;

  /// Version « À surveiller » : graves d'abord, repérées par une pastille, et rien du tout quand
  /// tout va bien.
  final bool attention;

  Color _color(BuildContext pContext, SensorAlert pAlert) {
    final vScheme = Theme.of(pContext).colorScheme;

    return switch (alertLevel(pAlert.kind)) {
      AlertLevel.critical => vScheme.error,
      AlertLevel.important => vScheme.tertiary,
      AlertLevel.info => vScheme.outline,
    };
  }

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vAlerts = dashboardAlerts(sensors, house, now);
    if (attention && vAlerts.isEmpty) {
      return const SizedBox.shrink(key: Key('dash-attention-none'));
    }

    return _card(
      Key(attention ? 'dash-attention' : 'dash-alerts'),
      attention ? vTexts.dashAttentionTitle : vTexts.dashAlertsTitle,
      pContext,
      [
        if (vAlerts.isEmpty)
          Text(vTexts.dashAlertsNone, key: const Key('dash-alerts-none'))
        else
          for (final vAlert in vAlerts)
            attention
                ? Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Row(
                      children: [
                        Icon(Icons.circle, size: 10, color: _color(pContext, vAlert)),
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

    return _card(const Key('dash-heating'), vTexts.dashHeatingTitle, pContext, [
      if (vState == null)
        Text(vTexts.dashHeatingNone)
      else
        Text(
          vState.isOn
              ? vTexts.dashHeatingOn(vUnits.temp(vState.roomC), vUnits.temp(vState.targetC))
              : vTexts.dashHeatingOff(vUnits.temp(vState.roomC)),
          key: Key(vState.isOn ? 'dash-stove-on' : 'dash-stove-off'),
        ),
    ]);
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

    return _card(const Key('dash-budget'), vTexts.dashBudgetTitle, pContext, [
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

/// Une pastille par pièce avec sa température ; toucher ouvre la fiche de la pièce.
class DashboardRoomsBlock extends StatelessWidget {
  const DashboardRoomsBlock({
    super.key,
    required this.sensors,
    required this.house,
    required this.links,
  });

  final List<Sensor> sensors;
  final House house;

  /// Reçoit la pièce demandée ; l'écran des capteurs ouvre la fiche par-dessus l'accueil.
  final ValueNotifier<RoomRequest?>? links;

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vUnits = UnitsScope.of(pContext);
    final vRooms = roomStatuses(sensors, house);

    return _card(const Key('dash-rooms'), vTexts.dashRoomsTitle, pContext, [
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
                label: Text('${vRoom.room} · ${vUnits.temp(vRoom.temp)}'),
                onPressed: links == null ? null : () => links!.value = RoomRequest(vRoom.room),
              ),
          ],
        ),
    ]);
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

    return _card(const Key('dash-curves'), vTexts.dashCurvesTitle, pContext, [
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
