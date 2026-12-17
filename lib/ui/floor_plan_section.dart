import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/floor_schematic.dart';
import '../logic/house.dart';
import '../logic/reading.dart';
import '../logic/rooms.dart';
import 'house_screen.dart' show floorName;
import 'dashboard_title.dart';
import 'units_scope.dart';
import 'chart_legend.dart';

/// Plan schématique des étages : une case par pièce, taille d'après la surface saisie, couleur
/// d'après la température du moment.
class FloorPlanSection extends StatelessWidget {
  const FloorPlanSection({super.key, required this.sensors, required this.house});

  final List<Sensor> sensors;
  final House house;

  /// Pixels par mètre de côté d'une case.
  static const _pixelsPerMeter = 28.0;
  static const _minWidth = 76.0;

  @override
  Widget build(BuildContext pContext) {
    final vFloors = floorSchematics(sensors, house);
    if (vFloors.isEmpty) {
      return const SizedBox.shrink();
    }
    final vTexts = AppLocalizations.of(pContext);
    final vUnits = UnitsScope.of(pContext);
    final vTheme = Theme.of(pContext).textTheme;
    final vAnyMissing = vFloors.any((pFloor) => pFloor.blocks.any((pBlock) => pBlock.area == null));

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          DashboardTitle(icon: Icons.layers, text: vTexts.floorPlanTitle),
          ChartLegend(
            items: [
              LegendItem(LegendMark.ramp, vTexts.legendTemp),
              LegendItem(LegendMark.outline, vTexts.legendSize),
            ],
          ),
          if (vAnyMissing) Text(vTexts.floorPlanNoArea, style: vTheme.bodySmall),
          const SizedBox(height: 8),
          for (final vFloor in vFloors) ...[
            if (vFloor.floor != null) Text(floorName(vTexts, vFloor.floor!)),
            const SizedBox(height: 4),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final vBlock in vFloor.blocks)
                  _Block(
                    key: Key('plan-${vBlock.room}'),
                    name: vBlock.room,
                    temp: vUnits.temp(vBlock.temp),
                    celsius: vBlock.temp,
                    width: (vBlock.side * _pixelsPerMeter).clamp(_minWidth, 220.0),
                    height: (vBlock.side * _pixelsPerMeter * 0.8).clamp(56.0, 180.0),
                    area: vBlock.area == null
                        ? null
                        : vTexts.roomSheetArea(vBlock.area!.round().toString()),
                  ),
              ],
            ),
            const SizedBox(height: 12),
          ],
        ],
      ),
    );
  }
}

class _Block extends StatelessWidget {
  const _Block({
    super.key,
    required this.name,
    required this.temp,
    required this.celsius,
    required this.width,
    required this.height,
    this.area,
  });

  final String name;
  final String temp;
  final double celsius;
  final double width;
  final double height;
  final String? area;

  @override
  Widget build(BuildContext pContext) {
    final vColor = heatColor(celsius);
    final vFill = Color.fromARGB(255, vColor.red, vColor.green, vColor.blue);
    final vText = vFill.computeLuminance() > 0.4 ? Colors.black : Colors.white;

    return Container(
      width: width,
      height: height,
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(color: vFill, borderRadius: BorderRadius.circular(4)),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.topLeft,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              name,
              style: TextStyle(color: vText),
              overflow: TextOverflow.ellipsis,
            ),
            Text(
              temp,
              style: TextStyle(color: vText, fontWeight: FontWeight.bold),
            ),
            if (area != null) Text(area!, style: TextStyle(color: vText, fontSize: 12)),
          ],
        ),
      ),
    );
  }
}
