import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/house.dart';
import '../logic/heat_points.dart';
import '../logic/heat_sources.dart';
import '../logic/plan_badges.dart';
import '../logic/plan_devices.dart';
import '../logic/house_plan.dart';
import '../logic/reading.dart';
import '../logic/rooms.dart';
import '../state/house_plan_controller.dart';
import 'dashboard_title.dart';
import 'house_screen.dart' show floorName;
import 'plan_badge_marker.dart';
import 'plan_heat_map.dart';
import 'plan_heat.dart';
import 'units_scope.dart';

/// Température de chaque pièce du plan d'après les capteurs rangés dans cette pièce.
Map<String, double> planRoomTemps(List<Sensor> pSensors, House pHouse) => {
  for (final vRoom in roomStatuses(pSensors, pHouse)) vRoom.room: vRoom.temp,
};

/// Bloc de l'accueil : le plan de la maison en petit, chaque pièce colorée par sa température.
/// Un toucher ouvre le plan complet. Sans plan dessiné, le bloc ne montre rien.
class DashboardPlanBlock extends StatefulWidget {
  const DashboardPlanBlock({
    super.key,
    required this.plan,
    required this.sensors,
    required this.house,
    required this.onOpen,
    this.infos = const [],
    this.badges = const {},
    this.height = PlanHeatMap.maxHeight,
  });

  /// Hauteur au plus du champ de chaleur, plus grande sur la tablette murale.
  final double height;

  final HousePlanController? plan;
  final List<Sensor> sensors;
  final House house;

  /// Ouvre le plan complet.
  final void Function(BuildContext pContext)? onOpen;

  /// État des appareils posés : le poêle allumé et les clims qui soufflent colorent le champ.
  final List<PlanDeviceInfo> infos;

  /// Pastilles d'alerte par pièce (gel, fenêtre ouverte).
  final Map<String, PlanBadge> badges;

  @override
  State<DashboardPlanBlock> createState() => _DashboardPlanBlockState();
}

class _DashboardPlanBlockState extends State<DashboardPlanBlock> {
  int? _floor;

  @override
  Widget build(BuildContext pContext) {
    final vController = widget.plan;
    if (vController == null) {
      return const SizedBox.shrink();
    }

    return ListenableBuilder(
      listenable: vController,
      builder: (pContext, _) {
        final vPlan = vController.plan;
        if (vPlan.isEmpty) {
          return const SizedBox.shrink();
        }
        final vTexts = AppLocalizations.of(pContext);
        final vFloor = vPlan.floors.contains(_floor) ? _floor! : vPlan.floors.first;

        return Column(
          key: const Key('dash-plan'),
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            DashboardTitle(icon: Icons.map_outlined, text: vTexts.dashPlanTitle),
            if (vPlan.floors.length > 1)
              Wrap(
                spacing: 8,
                children: [
                  for (final vLevel in vPlan.floors)
                    ChoiceChip(
                      key: Key('dash-plan-floor-$vLevel'),
                      label: Text(floorName(vTexts, vLevel)),
                      selected: vLevel == vFloor,
                      onSelected: (_) => setState(() => _floor = vLevel),
                    ),
                ],
              ),
            const SizedBox(height: 8),
            _floorView(pContext, vPlan, vFloor),
          ],
        );
      },
    );
  }

  /// Le champ de chaleur quand au moins deux capteurs sont posés sur l'étage, sinon le plan en
  /// cases colorées.
  Widget _floorView(BuildContext pContext, HousePlan pPlan, int pFloor) {
    final vTemps = planRoomTemps(widget.sensors, widget.house);
    final VoidCallback? vTap = widget.onOpen == null ? null : () => widget.onOpen!(pContext);
    final vHeat = heatPointsOf(
      plan: pPlan,
      floor: pFloor,
      sensors: widget.sensors,
      house: widget.house,
    );
    if (vHeat.placed < 2) {
      return PlanMiniature(
        plan: pPlan,
        floor: pFloor,
        temps: vTemps,
        badges: widget.badges,
        onTap: vTap,
      );
    }

    return PlanHeatMap(
      plan: pPlan,
      floor: pFloor,
      points: vHeat.points,
      temps: vTemps,
      sources: heatSourcesOf(plan: pPlan, floor: pFloor, infos: widget.infos, roomTemps: vTemps),
      badges: widget.badges,
      onTap: vTap,
      height: widget.height,
    );
  }
}

/// Un étage du plan, à petite échelle : une case par zone, colorée par la température de sa pièce
/// quand on la connaît, avec le nom de la pièce et sa température.
class PlanMiniature extends StatelessWidget {
  const PlanMiniature({
    super.key,
    required this.plan,
    required this.floor,
    required this.temps,
    this.badges = const {},
    this.onTap,
  });

  final HousePlan plan;
  final int floor;
  final Map<String, double> temps;
  final Map<String, PlanBadge> badges;
  final VoidCallback? onTap;

  /// Hauteur au plus du dessin, en pixels.
  static const maxHeight = 200.0;

  @override
  Widget build(BuildContext pContext) {
    final vRooms = [
      for (final vRoom in plan.rooms)
        if (vRoom.floor == floor) vRoom,
    ];
    if (vRooms.isEmpty) {
      return const SizedBox.shrink();
    }
    final vLeft = vRooms.map((pRoom) => pRoom.left).reduce((pA, pB) => pA < pB ? pA : pB);
    final vTop = vRooms.map((pRoom) => pRoom.top).reduce((pA, pB) => pA < pB ? pA : pB);
    final vRight = vRooms.map((pRoom) => pRoom.right).reduce((pA, pB) => pA > pB ? pA : pB);
    final vBottom = vRooms.map((pRoom) => pRoom.bottom).reduce((pA, pB) => pA > pB ? pA : pB);
    final vScheme = Theme.of(pContext).colorScheme;
    final vUnits = UnitsScope.of(pContext);

    return LayoutBuilder(
      builder: (pContext, pBox) {
        final vWidth = (vRight - vLeft).toDouble();
        final vDepth = (vBottom - vTop).toDouble();
        final vScale = [
          pBox.maxWidth / vWidth,
          maxHeight / vDepth,
        ].reduce((pA, pB) => pA < pB ? pA : pB);

        return Align(
          alignment: Alignment.centerLeft,
          child: GestureDetector(
            key: const Key('dash-plan-canvas'),
            onTap: onTap,
            child: SizedBox(
              width: vWidth * vScale,
              height: vDepth * vScale,
              child: Stack(
                children: [
                  for (final vRoom in vRooms)
                    for (final (vIndex, vZone) in vRoom.zones.indexed)
                      Positioned(
                        left: (vZone.x - vLeft) * vScale,
                        top: (vZone.y - vTop) * vScale,
                        width: vZone.width * vScale,
                        height: vZone.depth * vScale,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: temps[vRoom.name] == null
                                ? vScheme.surfaceContainerHighest
                                : planHeatColor(temps[vRoom.name]!).withValues(alpha: 0.6),
                            border: Border.all(color: vScheme.outline),
                          ),
                          child: vIndex == 0
                              ? Center(
                                  child: Text(
                                    temps[vRoom.name] == null
                                        ? vRoom.name
                                        : '${vRoom.name}\n${vUnits.temp(temps[vRoom.name]!)}',
                                    textAlign: TextAlign.center,
                                    overflow: TextOverflow.clip,
                                    style: Theme.of(pContext).textTheme.labelSmall,
                                  ),
                                )
                              : null,
                        ),
                      ),
                  for (final vRoom in vRooms)
                    if (badges[vRoom.name] != null)
                      planBadgeMarker(
                        pContext,
                        badges[vRoom.name]!,
                        pRoom: vRoom.name,
                        pLeft: (vRoom.zones.first.x - vLeft) * vScale,
                        pTop: (vRoom.zones.first.y - vTop) * vScale,
                        pWidth: vRoom.zones.first.width * vScale,
                      ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
