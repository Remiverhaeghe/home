import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/heat_field.dart';
import '../logic/house_plan.dart';
import '../logic/plan_badges.dart';
import 'plan_badge_marker.dart';
import 'units_scope.dart';

/// Un étage du plan en champ de chaleur : la température estimée entre les capteurs, une courbe
/// fine tous les demi-degrés, les murs qui arrêtent la chaleur, et le nom et la température de
/// chaque pièce au centre de sa première zone.
class PlanHeatMap extends StatelessWidget {
  const PlanHeatMap({
    super.key,
    required this.plan,
    required this.floor,
    required this.points,
    required this.temps,
    this.sources = const [],
    this.badges = const {},
    this.focus,
    this.onTap,
    this.height = maxHeight,
  });

  final HousePlan plan;
  final int floor;
  final List<HeatPoint> points;

  /// Température de chaque pièce, par nom, pour les textes.
  final Map<String, double> temps;
  final List<HeatSource> sources;

  /// Pastille d'alerte de chaque pièce qui en a une, par nom de pièce.
  final Map<String, PlanBadge> badges;

  /// Nom d'une pièce à montrer seule : le dessin se resserre sur elle, les autres s'estompent.
  final String? focus;
  final VoidCallback? onTap;

  /// Hauteur au plus du dessin, en pixels : [maxHeight] par défaut, plus grande sur une tablette.
  final double height;

  static const maxHeight = 260.0;

  /// Côté visé d'une cellule du champ, en pixels.
  static const _cellPixels = 3.0;

  @override
  Widget build(BuildContext pContext) {
    final vAll = plan.roomsOn(floor);
    final vRooms = focus == null ? vAll : [...vAll.where((pRoom) => pRoom.name == focus)];
    if (vRooms.isEmpty) {
      return const SizedBox.shrink();
    }
    final vLeft = vRooms.map((pRoom) => pRoom.left).reduce((pA, pB) => pA < pB ? pA : pB);
    final vTop = vRooms.map((pRoom) => pRoom.top).reduce((pA, pB) => pA < pB ? pA : pB);
    final vRight = vRooms.map((pRoom) => pRoom.right).reduce((pA, pB) => pA > pB ? pA : pB);
    final vBottom = vRooms.map((pRoom) => pRoom.bottom).reduce((pA, pB) => pA > pB ? pA : pB);
    final vTexts = AppLocalizations.of(pContext);
    final vUnits = UnitsScope.of(pContext);
    final vStyle = Theme.of(pContext).textTheme.labelSmall;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LayoutBuilder(
          builder: (pContext, pBox) {
            final vWidth = (vRight - vLeft).toDouble();
            final vDepth = (vBottom - vTop).toDouble();
            final vScale = [
              pBox.maxWidth / vWidth,
              height / vDepth,
            ].reduce((pA, pB) => pA < pB ? pA : pB);
            final vCols = (vWidth * vScale / _cellPixels).round().clamp(24, 220);
            final vGrid = heatGrid(
              HeatField(plan: plan, floor: floor, points: points, sources: sources),
              left: vLeft,
              top: vTop,
              right: vRight,
              bottom: vBottom,
              cols: vCols,
            );

            return Align(
              alignment: Alignment.centerLeft,
              child: GestureDetector(
                key: const Key('dash-plan-canvas'),
                onTap: onTap,
                child: Semantics(
                  label: vTexts.dashPlanHeatLabel,
                  excludeSemantics: true,
                  child: SizedBox(
                    width: vWidth * vScale,
                    height: vDepth * vScale,
                    child: Stack(
                      children: [
                        Positioned.fill(
                          child: CustomPaint(
                            key: const Key('heat-map'),
                            painter: _HeatPainter(
                              grid: vGrid,
                              contours: heatContours(vGrid),
                              zones: [
                                for (final vRoom in vRooms)
                                  for (final vZone in vRoom.zones) vZone,
                              ],
                              dimmed: [
                                for (final vRoom in vAll)
                                  if (focus != null && vRoom.name != focus)
                                    for (final vZone in vRoom.zones) vZone,
                              ],
                              scale: vScale,
                              left: vLeft,
                              top: vTop,
                              veil: Theme.of(pContext).colorScheme.onSurface.withValues(alpha: 0.4),
                            ),
                          ),
                        ),
                        for (final vRoom in vRooms)
                          Positioned(
                            left: (vRoom.zones.first.x - vLeft) * vScale,
                            top: (vRoom.zones.first.y - vTop) * vScale,
                            width: vRoom.zones.first.width * vScale,
                            height: vRoom.zones.first.depth * vScale,
                            child: Center(
                              child: Text(
                                temps[vRoom.name] == null
                                    ? vRoom.name
                                    : '${vRoom.name}\n${vUnits.temp(temps[vRoom.name]!)}',
                                textAlign: TextAlign.center,
                                overflow: TextOverflow.clip,
                                style: vStyle?.copyWith(
                                  color: temps[vRoom.name] != null && heatIsWarm(temps[vRoom.name]!)
                                      ? const Color(0xFF0A0F16)
                                      : Colors.white,
                                ),
                              ),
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
              ),
            );
          },
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Text(vUnits.temp(heatRampMin), style: vStyle),
            const SizedBox(width: 8),
            Expanded(
              child: Container(
                key: const Key('heat-map-legend'),
                height: 6,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(3),
                  gradient: LinearGradient(
                    colors: [
                      for (var vTemp = heatRampMin; vTemp <= heatRampMax; vTemp += 2.5)
                        Color(heatRampColor(vTemp)),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(vUnits.temp(heatRampMax), style: vStyle),
          ],
        ),
        const SizedBox(height: 4),
        Text(vTexts.dashPlanHeatHint, style: vStyle),
      ],
    );
  }
}

class _HeatPainter extends CustomPainter {
  _HeatPainter({
    required this.grid,
    required this.contours,
    required this.zones,
    required this.dimmed,
    required this.scale,
    required this.left,
    required this.top,
    required this.veil,
  });

  final HeatGrid grid;
  final List<HeatContour> contours;
  final List<PlanZone> zones;

  /// Zones des pièces estompées quand une seule pièce est mise en avant.
  final List<PlanZone> dimmed;
  final double scale;
  final int left;
  final int top;

  /// Voile posé sur les pièces estompées : clair sur fond sombre, sombre sur fond clair, jamais un
  /// aplat noir.
  final Color veil;

  @override
  void paint(Canvas pCanvas, Size pSize) {
    // Les pièces voisines débordent du cadre resserré sur la pièce : sans découpe, leur voile
    // grisait le reste de l'écran
    pCanvas.clipRect(Offset.zero & pSize);
    final vCell = grid.cell * scale;
    final vPaint = Paint()..isAntiAlias = false;
    for (var vRow = 0; vRow < grid.rows; vRow++) {
      for (var vCol = 0; vCol < grid.cols; vCol++) {
        final vValue = grid.valueAt(vCol, vRow);
        if (vValue == null) {
          continue;
        }
        vPaint.color = Color(heatRampColor(vValue));
        pCanvas.drawRect(
          Rect.fromLTWH(vCol * vCell, vRow * vCell, vCell + 0.6, vCell + 0.6),
          vPaint,
        );
      }
    }
    for (final vContour in contours) {
      vPaint.color = Colors.white.withValues(alpha: vContour.major ? 0.3 : 0.12);
      pCanvas.drawRect(
        Rect.fromLTWH(vContour.col * vCell, vContour.row * vCell, vCell, vCell),
        vPaint,
      );
    }
    final vVeil = Paint()..color = veil;
    for (final vZone in dimmed) {
      pCanvas.drawRect(
        Rect.fromLTWH(
          (vZone.x - left) * scale,
          (vZone.y - top) * scale,
          vZone.width * scale,
          vZone.depth * scale,
        ),
        vVeil,
      );
    }
    final vWall = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = Colors.white.withValues(alpha: 0.75);
    for (final vZone in zones) {
      pCanvas.drawRect(
        Rect.fromLTWH(
          (vZone.x - left) * scale,
          (vZone.y - top) * scale,
          vZone.width * scale,
          vZone.depth * scale,
        ),
        vWall,
      );
    }
  }

  @override
  bool shouldRepaint(_HeatPainter pOld) =>
      pOld.grid != grid ||
      pOld.contours != contours ||
      pOld.scale != scale ||
      pOld.dimmed != dimmed ||
      pOld.veil != veil;
}
