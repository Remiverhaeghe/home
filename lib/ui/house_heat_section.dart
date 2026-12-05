import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/heat_field.dart' show HeatSource;
import '../logic/heat_points.dart';
import '../logic/heat_replay.dart';
import '../logic/heat_sources.dart';
import '../logic/plan_devices.dart';
import '../logic/house.dart';
import '../logic/reading.dart';
import '../state/house_plan_controller.dart';
import 'dashboard_plan_block.dart' show planRoomTemps;
import 'house_screen.dart' show floorName;
import 'plan_heat_map.dart';

/// Tête de l'onglet Maison : le champ de chaleur d'un étage, et un curseur qui rejoue les dernières
/// 24 heures d'après les relevés gardés. À droite, le curseur est sur l'instant présent.
class HouseHeatSection extends StatefulWidget {
  const HouseHeatSection({
    super.key,
    required this.plan,
    required this.sensors,
    required this.house,
    this.infos,
    this.clock = DateTime.now,
  });

  final HousePlanController plan;
  final List<Sensor> sensors;
  final House house;

  /// État des appareils posés ; le poêle et les clims allumés chauffent le champ de l'instant
  /// présent. Le passé n'en garde pas la trace : le rejeu n'en montre pas.
  final List<PlanDeviceInfo> Function()? infos;
  final DateTime Function() clock;

  @override
  State<HouseHeatSection> createState() => _HouseHeatSectionState();
}

class _HouseHeatSectionState extends State<HouseHeatSection> {
  int? _floor;

  /// Position du curseur dans [replayMoments] ; null tant qu'on n'y a pas touché (instant présent).
  int? _step;

  @override
  Widget build(BuildContext pContext) {
    return ListenableBuilder(
      listenable: widget.plan,
      builder: (pContext, _) {
        final vPlan = widget.plan.plan;
        if (vPlan.isEmpty) {
          return const SizedBox.shrink();
        }
        final vTexts = AppLocalizations.of(pContext);
        final vTheme = Theme.of(pContext).textTheme;
        final vFloor = vPlan.floors.contains(_floor) ? _floor! : vPlan.floors.first;
        final vMoments = replayMoments(widget.clock());
        final vStep = _step ?? vMoments.length - 1;
        final vIsNow = vStep == vMoments.length - 1;
        final vAt = vMoments[vStep];
        final vSensors = vIsNow ? widget.sensors : sensorsAt(widget.sensors, vAt);
        final vHeat = heatPointsOf(
          plan: vPlan,
          floor: vFloor,
          sensors: vSensors,
          house: widget.house,
        );

        final vTemps = planRoomTemps(vSensors, widget.house);
        final vSources = vIsNow && widget.infos != null
            ? heatSourcesOf(
                plan: vPlan,
                floor: vFloor,
                infos: widget.infos!(),
                roomTemps: vTemps,
              )
            : const <HeatSource>[];

        return Padding(
          key: const Key('house-heat'),
          padding: const EdgeInsets.only(bottom: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(vTexts.houseHeatTitle, style: vTheme.titleMedium),
              if (vPlan.floors.length > 1)
                Wrap(
                  spacing: 8,
                  children: [
                    for (final vLevel in vPlan.floors)
                      ChoiceChip(
                        key: Key('house-heat-floor-$vLevel'),
                        label: Text(floorName(vTexts, vLevel)),
                        selected: vLevel == vFloor,
                        onSelected: (_) => setState(() => _floor = vLevel),
                      ),
                  ],
                ),
              const SizedBox(height: 8),
              if (vHeat.points.isEmpty)
                Text(vTexts.houseHeatNoData, key: const Key('house-heat-empty'))
              else
                PlanHeatMap(
                  plan: vPlan,
                  floor: vFloor,
                  points: vHeat.points,
                  temps: vTemps,
                  sources: vSources,
                ),
              Slider(
                key: const Key('house-heat-slider'),
                min: 0,
                max: (vMoments.length - 1).toDouble(),
                divisions: vMoments.length - 1,
                value: vStep.toDouble(),
                label: vIsNow
                    ? vTexts.houseHeatNow
                    : DateFormat.Hm(Localizations.localeOf(pContext).toString()).format(vAt),
                onChanged: (pValue) => setState(() => _step = pValue.round()),
              ),
              Text(
                vIsNow
                    ? vTexts.houseHeatNow
                    : vTexts.houseHeatAt(
                        DateFormat.Hm(Localizations.localeOf(pContext).toString()).format(vAt),
                      ),
                key: const Key('house-heat-time'),
                style: vTheme.bodySmall,
              ),
            ],
          ),
        );
      },
    );
  }
}
