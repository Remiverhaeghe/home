import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/heat_field.dart';
import '../logic/house_plan.dart';
import '../logic/room_3d.dart';

/// La pièce en perspective, qu'on fait tourner du doigt : le sol coloré par le champ de chaleur,
/// les murs du contour en dégradé du sol au plafond. Dessinée à la main, sans bibliothèque.
class RoomView3d extends StatefulWidget {
  const RoomView3d({
    super.key,
    required this.field,
    required this.room,
    required this.ceiling,
    this.spread = 0,
  });

  final HeatField field;
  final PlanRoom room;

  /// Hauteur sous plafond, en mètres.
  final double ceiling;

  /// Écart de température estimé du sol au plafond, en °C.
  final double spread;

  /// Hauteur du dessin, en pixels.
  static const height = 230.0;

  @override
  State<RoomView3d> createState() => _RoomView3dState();
}

class _RoomView3dState extends State<RoomView3d> {
  var _camera = const Camera3();

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vStyle = Theme.of(pContext).textTheme.labelSmall;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          label: vTexts.roomViews3dLabel,
          excludeSemantics: true,
          child: GestureDetector(
            key: const Key('room-3d'),
            behavior: HitTestBehavior.opaque,
            onPanUpdate: (pDetails) =>
                setState(() => _camera = _camera.dragged(pDetails.delta.dx, pDetails.delta.dy)),
            child: SizedBox(
              height: RoomView3d.height,
              width: double.infinity,
              child: CustomPaint(
                painter: _Room3dPainter(
                  field: widget.field,
                  room: widget.room,
                  ceiling: widget.ceiling,
                  spread: widget.spread,
                  camera: _camera,
                ),
              ),
            ),
          ),
        ),
        Row(
          children: [
            Expanded(child: Text(vTexts.roomViews3dHint, style: vStyle)),
            if (!_camera.isStart)
              TextButton(
                key: const Key('room-3d-reset'),
                onPressed: () => setState(() => _camera = const Camera3()),
                child: Text(vTexts.roomViews3dReset),
              ),
          ],
        ),
      ],
    );
  }
}

class _Room3dPainter extends CustomPainter {
  _Room3dPainter({
    required this.field,
    required this.room,
    required this.ceiling,
    required this.spread,
    required this.camera,
  });

  final HeatField field;
  final PlanRoom room;
  final double ceiling;
  final double spread;
  final Camera3 camera;

  /// Colonnes de la grille du sol.
  static const _cols = 28;

  @override
  void paint(Canvas pCanvas, Size pSize) {
    final vHeight = ceiling * 1000;
    final vWidth = (room.right - room.left).toDouble();
    final vDepth = (room.bottom - room.top).toDouble();
    final vCenter = Pt3(room.left + vWidth / 2, room.top + vDepth / 2, vHeight / 2);
    final vRadius = math.sqrt(vWidth * vWidth + vDepth * vDepth + vHeight * vHeight) / 2;

    // Cadre : on projette les huit coins à l'échelle 1 pour trouver celle qui remplit le dessin.
    var vMinX = double.infinity;
    var vMaxX = -double.infinity;
    var vMinY = double.infinity;
    var vMaxY = -double.infinity;
    for (final vX in [room.left, room.right]) {
      for (final vY in [room.top, room.bottom]) {
        for (final vZ in [0.0, vHeight]) {
          final vPoint = camera.project(
            Pt3(vX.toDouble(), vY.toDouble(), vZ),
            vCenter,
            radius: vRadius,
            scale: 1,
          );
          vMinX = math.min(vMinX, vPoint.dx);
          vMaxX = math.max(vMaxX, vPoint.dx);
          vMinY = math.min(vMinY, vPoint.dy);
          vMaxY = math.max(vMaxY, vPoint.dy);
        }
      }
    }
    final vScale = 0.92 * math.min(pSize.width / (vMaxX - vMinX), pSize.height / (vMaxY - vMinY));
    final vOffset = Offset(
      pSize.width / 2 - (vMinX + vMaxX) / 2 * vScale,
      pSize.height / 2 - (vMinY + vMaxY) / 2 * vScale,
    );
    Offset screen(double pX, double pY, double pZ) {
      final vPoint = camera.project(Pt3(pX, pY, pZ), vCenter, radius: vRadius, scale: vScale);

      return Offset(vPoint.dx, vPoint.dy) + vOffset;
    }

    _paintFloor(pCanvas, screen);

    // Murs : du plus loin au plus proche ; ceux qui regardent l'œil restent très légers.
    final vWalls = roomWalls(room);
    final vSorted = [...vWalls]
      ..sort((pA, pB) {
        double depth(WallSegment pWall) => camera
            .project(
              Pt3(pWall.midX.toDouble(), pWall.midY.toDouble(), 0),
              vCenter,
              radius: vRadius,
              scale: 1,
            )
            .depth;

        return depth(pB).compareTo(depth(pA));
      });
    for (final vWall in vSorted) {
      _paintWall(pCanvas, vWall, vHeight, vCenter, vRadius, screen);
    }
  }

  void _paintFloor(Canvas pCanvas, Offset Function(double, double, double) pScreen) {
    final vGrid = heatGrid(
      field,
      left: room.left,
      top: room.top,
      right: room.right,
      bottom: room.bottom,
      cols: _cols,
    );
    final vPaint = Paint()..isAntiAlias = true;
    for (var vRow = 0; vRow < vGrid.rows; vRow++) {
      for (var vCol = 0; vCol < vGrid.cols; vCol++) {
        final vValue = vGrid.valueAt(vCol, vRow);
        final vX = vGrid.left + vCol * vGrid.cell;
        final vY = vGrid.top + vRow * vGrid.cell;
        final vInside =
            vValue != null &&
            field.plan
                    .roomAt(
                      field.floor,
                      (vX + vGrid.cell / 2).round(),
                      (vY + vGrid.cell / 2).round(),
                    )
                    ?.name ==
                room.name;
        if (!vInside) {
          continue;
        }
        final vPath = Path()
          ..moveTo(pScreen(vX, vY, 0).dx, pScreen(vX, vY, 0).dy)
          ..lineTo(pScreen(vX + vGrid.cell, vY, 0).dx, pScreen(vX + vGrid.cell, vY, 0).dy)
          ..lineTo(
            pScreen(vX + vGrid.cell, vY + vGrid.cell, 0).dx,
            pScreen(vX + vGrid.cell, vY + vGrid.cell, 0).dy,
          )
          ..lineTo(pScreen(vX, vY + vGrid.cell, 0).dx, pScreen(vX, vY + vGrid.cell, 0).dy)
          ..close();
        vPaint.color = Color(heatRampColor(vValue));
        pCanvas.drawPath(vPath, vPaint);
        // Joint d'un demi-pixel pour qu'aucune fente ne laisse voir le fond.
        pCanvas.drawPath(
          vPath,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 0.6
            ..color = vPaint.color,
        );
      }
    }
  }

  void _paintWall(
    Canvas pCanvas,
    WallSegment pWall,
    double pHeight,
    Pt3 pCenter,
    double pRadius,
    Offset Function(double, double, double) pScreen,
  ) {
    final vBase = field.at(pWall.midX - pWall.outX * 150, pWall.midY - pWall.outY * 150);
    if (vBase == null) {
      return;
    }
    // Du côté de l'œil, le mur est un simple liseré : on garde le sol visible.
    double depthAt(Pt3 pPoint) =>
        camera.project(pPoint, pCenter, radius: pRadius, scale: 1).depth;
    final vFacing =
        depthAt(Pt3(pWall.midX + pWall.outX * 100.0, pWall.midY + pWall.outY * 100.0, 0)) <
        depthAt(Pt3(pWall.midX.toDouble(), pWall.midY.toDouble(), 0));
    final vAlpha = vFacing ? 0.1 : 0.55;
    final vA = pScreen(pWall.ax.toDouble(), pWall.ay.toDouble(), 0);
    final vB = pScreen(pWall.bx.toDouble(), pWall.by.toDouble(), 0);
    final vC = pScreen(pWall.bx.toDouble(), pWall.by.toDouble(), pHeight);
    final vD = pScreen(pWall.ax.toDouble(), pWall.ay.toDouble(), pHeight);
    final vPath = Path()
      ..moveTo(vA.dx, vA.dy)
      ..lineTo(vB.dx, vB.dy)
      ..lineTo(vC.dx, vC.dy)
      ..lineTo(vD.dx, vD.dy)
      ..close();
    final vRect = vPath.getBounds();
    pCanvas.drawPath(
      vPath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
          colors: [
            Color(heatRampColor(vBase - spread / 2)).withValues(alpha: vAlpha),
            Color(heatRampColor(vBase + spread / 2)).withValues(alpha: vAlpha),
          ],
        ).createShader(vRect),
    );
    pCanvas.drawPath(
      vPath,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = Colors.white.withValues(alpha: vFacing ? 0.5 : 0.7),
    );
  }

  @override
  bool shouldRepaint(_Room3dPainter pOld) =>
      pOld.camera.yaw != camera.yaw ||
      pOld.camera.pitch != camera.pitch ||
      pOld.field != field ||
      pOld.room != room ||
      pOld.ceiling != ceiling ||
      pOld.spread != spread;
}
