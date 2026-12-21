import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/heat_field.dart';
import '../logic/heat_points.dart';
import '../logic/heat_slice.dart';
import '../logic/heat_sources.dart';
import '../logic/house.dart';
import '../logic/house_plan.dart';
import '../logic/plan_devices.dart';
import '../logic/reading.dart';
import 'dashboard_plan_block.dart' show planRoomTemps;
import 'plan_heat_map.dart';
import 'room_view_3d.dart';
import 'expandable_text.dart';

/// Une pièce vue de deux côtés sur le même écran : de dessus (le champ de chaleur resserré sur
/// elle, les voisines estompées) et de côté (la coupe du sol au plafond). Sans la pièce sur le
/// plan, ou sans aucune mesure, rien.
class RoomViews extends StatelessWidget {
  const RoomViews({
    super.key,
    required this.plan,
    required this.room,
    required this.sensors,
    required this.house,
    this.infos = const [],
    this.ceiling,
  });

  final HousePlan plan;
  final String room;
  final List<Sensor> sensors;
  final House house;

  /// État des appareils posés : le poêle et les clims allumés chauffent le champ.
  final List<PlanDeviceInfo> infos;

  /// Hauteur sous plafond en mètres, quand la fiche la donne.
  final double? ceiling;

  @override
  Widget build(BuildContext pContext) {
    final vRoom = plan.roomNamed(room);
    if (vRoom == null) {
      return const SizedBox.shrink();
    }
    final vHeat = heatPointsOf(plan: plan, floor: vRoom.floor, sensors: sensors, house: house);
    if (vHeat.points.isEmpty) {
      return const SizedBox.shrink();
    }
    final vTexts = AppLocalizations.of(pContext);
    final vTheme = Theme.of(pContext).textTheme;
    final vTemps = planRoomTemps(sensors, house);
    final vSources = heatSourcesOf(plan: plan, floor: vRoom.floor, infos: infos, roomTemps: vTemps);
    final vField = HeatField(
      plan: plan,
      floor: vRoom.floor,
      points: vHeat.points,
      sources: vSources,
    );
    final vNumber = NumberFormat('0.0', Localizations.localeOf(pContext).toString());

    return Column(
      key: const Key('room-views'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(vTexts.roomViewsTop, style: vTheme.titleMedium),
        const SizedBox(height: 8),
        PlanHeatMap(
          plan: plan,
          floor: vRoom.floor,
          points: vHeat.points,
          temps: vTemps,
          sources: vSources,
          focus: room,
        ),
        const SizedBox(height: 16),
        Text(vTexts.roomViewsSide, style: vTheme.titleMedium),
        const SizedBox(height: 8),
        RoomSideView(
          slice: heatSlice(vField, vRoom, ceiling: ceiling, shape: vRoom.ceiling),
        ),
        const SizedBox(height: 4),
        ExpandableText(vTexts.roomViewsSideHint, style: vTheme.labelSmall),
        if (ceiling == null && vRoom.ceiling == null)
          Text(
            vTexts.roomViewsAssumed(vNumber.format(heatDefaultCeiling)),
            key: const Key('room-views-assumed'),
            style: vTheme.labelSmall,
          ),
        const SizedBox(height: 16),
        Text(vTexts.roomViews3dLabel, style: vTheme.titleMedium),
        const SizedBox(height: 8),
        RoomView3d(
          field: vField,
          room: vRoom,
          ceiling: ceiling ?? heatDefaultCeiling,
          spread: heatStratPerMeter * (ceiling ?? heatDefaultCeiling),
          items: plan.itemsIn(vRoom.name),
        ),
        const SizedBox(height: 4),
        Text(vTexts.roomViews3dHint, style: vTheme.labelSmall),
      ],
    );
  }
}

/// La coupe d'une pièce : une grille de cases colorées du plafond au sol, avec la largeur et la
/// hauteur de la pièce.
class RoomSideView extends StatelessWidget {
  const RoomSideView({super.key, required this.slice});

  final HeatSlice slice;

  /// Hauteur au plus du dessin, en pixels.
  static const maxHeight = 150.0;

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vStyle = Theme.of(pContext).textTheme.labelSmall;
    final vNumber = NumberFormat('0.0', Localizations.localeOf(pContext).toString());

    return LayoutBuilder(
      builder: (pContext, pBox) {
        final vScale = [
          pBox.maxWidth / slice.width,
          maxHeight / slice.height,
        ].reduce((pA, pB) => pA < pB ? pA : pB);

        return Align(
          alignment: Alignment.centerLeft,
          child: Semantics(
            label: vTexts.roomViewsSideLabel,
            excludeSemantics: true,
            child: SizedBox(
              width: slice.width * vScale,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    key: const Key('room-side'),
                    width: slice.width * vScale,
                    height: slice.height * vScale,
                    child: CustomPaint(painter: _SlicePainter(slice)),
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 12,
                    children: [
                      Text(
                        vTexts.roomViewsWidth(vNumber.format(slice.width / 1000)),
                        style: vStyle,
                      ),
                      Text(
                        vTexts.roomViewsHeight(vNumber.format(slice.height / 1000)),
                        style: vStyle,
                      ),
                    ],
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

class _SlicePainter extends CustomPainter {
  _SlicePainter(this.slice);

  final HeatSlice slice;

  @override
  void paint(Canvas pCanvas, Size pSize) {
    final vCellWidth = pSize.width / slice.cols;
    final vCellHeight = pSize.height / slice.rows;
    final vPaint = Paint()..isAntiAlias = false;
    for (var vRow = 0; vRow < slice.rows; vRow++) {
      for (var vCol = 0; vCol < slice.cols; vCol++) {
        final vValue = slice.valueAt(vCol, vRow);
        if (vValue == null) {
          continue;
        }
        vPaint.color = Color(heatRampColor(vValue));
        pCanvas.drawRect(
          Rect.fromLTWH(vCol * vCellWidth, vRow * vCellHeight, vCellWidth + 0.6, vCellHeight + 0.6),
          vPaint,
        );
      }
    }
    // Contour : le sol, les deux murs et le plafond, qui suit le rampant colonne par colonne.
    final vOutline = Path()..moveTo(0, pSize.height);
    for (var vCol = 0; vCol < slice.cols; vCol++) {
      final vTop = pSize.height * (1 - slice.columnHeights[vCol] / slice.height);
      vOutline
        ..lineTo(vCol * vCellWidth, vTop)
        ..lineTo((vCol + 1) * vCellWidth, vTop);
    }
    vOutline
      ..lineTo(pSize.width, pSize.height)
      ..close();
    pCanvas.drawPath(
      vOutline,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = Colors.white.withValues(alpha: 0.75),
    );
  }

  @override
  bool shouldRepaint(_SlicePainter pOld) => pOld.slice != slice;
}
