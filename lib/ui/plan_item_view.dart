import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../logic/plan_items.dart';

/// Taille minimale, en pixels, de la zone où l'on attrape un élément du plan.
const planItemTouch = 28.0;

/// Dessin d'un élément du plan vu de dessus, dans le rectangle donné par sa largeur et sa
/// profondeur avant rotation. Une ouverture se dessine sur le mur : la porte avec son battant et
/// son arc, la fenêtre avec son vitrage.
class PlanItemPainter extends CustomPainter {
  const PlanItemPainter({
    required this.kind,
    required this.fill,
    required this.line,
    required this.accent,
    required this.gap,
  });

  final PlanItemKind kind;

  /// Remplissage d'un meuble, trait, couleur du vitrage et couleur du fond (pour percer le mur).
  final Color fill;
  final Color line;
  final Color accent;
  final Color gap;

  @override
  void paint(Canvas pCanvas, Size pSize) {
    final vLine = Paint()
      ..color = line
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    final vFill = Paint()..color = fill;
    if (kind.isOpening) {
      _opening(pCanvas, pSize, vLine);

      return;
    }
    final vBox = Offset.zero & pSize;
    final vRound = RRect.fromRectAndRadius(vBox, const Radius.circular(3));
    switch (kind) {
      case PlanItemKind.roundTable:
        pCanvas.drawOval(vBox, vFill);
        pCanvas.drawOval(vBox, vLine);
      case PlanItemKind.chair:
        pCanvas.drawRRect(vRound, vFill);
        pCanvas.drawRRect(vRound, vLine);
        pCanvas.drawLine(
          Offset(pSize.width * 0.12, pSize.height * 0.14),
          Offset(pSize.width * 0.88, pSize.height * 0.14),
          vLine..strokeWidth = 2.4,
        );
      case PlanItemKind.sofa:
        pCanvas.drawRRect(vRound, vFill);
        pCanvas.drawRRect(vRound, vLine);
        pCanvas.drawLine(
          Offset(pSize.width * 0.1, pSize.height * 0.3),
          Offset(pSize.width * 0.9, pSize.height * 0.3),
          vLine,
        );
        pCanvas.drawLine(
          Offset(pSize.width * 0.1, pSize.height * 0.3),
          Offset(pSize.width * 0.1, pSize.height),
          vLine,
        );
        pCanvas.drawLine(
          Offset(pSize.width * 0.9, pSize.height * 0.3),
          Offset(pSize.width * 0.9, pSize.height),
          vLine,
        );
      case PlanItemKind.bed:
        pCanvas.drawRRect(vRound, vFill);
        pCanvas.drawRRect(vRound, vLine);
        for (final vLeft in [0.08, 0.54]) {
          pCanvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTWH(
                pSize.width * vLeft,
                pSize.height * 0.05,
                pSize.width * 0.38,
                pSize.height * 0.16,
              ),
              const Radius.circular(2),
            ),
            vLine,
          );
        }
        pCanvas.drawLine(
          Offset(0, pSize.height * 0.38),
          Offset(pSize.width, pSize.height * 0.38),
          vLine,
        );
      case PlanItemKind.shelf:
        pCanvas.drawRect(vBox, vFill);
        pCanvas.drawRect(vBox, vLine);
        for (var vAt = 1; vAt < 4; vAt++) {
          final vX = pSize.width * vAt / 4;
          pCanvas.drawLine(Offset(vX, 0), Offset(vX, pSize.height), vLine);
        }
      case PlanItemKind.stairs:
        pCanvas.drawRect(vBox, vFill);
        pCanvas.drawRect(vBox, vLine);
        for (var vStep = 1; vStep < 9; vStep++) {
          final vY = pSize.height * vStep / 9;
          pCanvas.drawLine(Offset(0, vY), Offset(pSize.width, vY), vLine);
        }
        _arrow(pCanvas, pSize, vLine);
      case PlanItemKind.airConditioner:
        pCanvas.drawRRect(vRound, vFill);
        pCanvas.drawRRect(vRound, vLine);
        for (var vAt = 1; vAt < 4; vAt++) {
          final vY = pSize.height * vAt / 4;
          pCanvas.drawLine(Offset(pSize.width * 0.1, vY), Offset(pSize.width * 0.9, vY), vLine);
        }
      case PlanItemKind.pelletStove:
        pCanvas.drawRRect(vRound, vFill);
        pCanvas.drawRRect(vRound, vLine);
        final vRadius = math.min(pSize.width, pSize.height) * 0.28;
        pCanvas.drawCircle(vBox.center, vRadius, Paint()..color = accent);
        pCanvas.drawCircle(vBox.center, vRadius, vLine);
      case PlanItemKind.other:
        pCanvas.drawRRect(vRound, vFill);
        pCanvas.drawRRect(vRound, vLine);
        pCanvas.drawLine(vBox.topLeft, vBox.bottomRight, vLine);
        pCanvas.drawLine(vBox.topRight, vBox.bottomLeft, vLine);
      default:
        pCanvas.drawRRect(vRound, vFill);
        pCanvas.drawRRect(vRound, vLine);
    }
  }

  /// Flèche vers le haut au milieu de l'escalier.
  void _arrow(Canvas pCanvas, Size pSize, Paint pLine) {
    final vX = pSize.width / 2;
    final vHead = math.min(pSize.width * 0.25, 6.0);
    pCanvas.drawLine(Offset(vX, pSize.height * 0.9), Offset(vX, pSize.height * 0.1), pLine);
    pCanvas.drawLine(
      Offset(vX, pSize.height * 0.1),
      Offset(vX - vHead, pSize.height * 0.1 + vHead),
      pLine,
    );
    pCanvas.drawLine(
      Offset(vX, pSize.height * 0.1),
      Offset(vX + vHead, pSize.height * 0.1 + vHead),
      pLine,
    );
  }

  void _opening(Canvas pCanvas, Size pSize, Paint pLine) {
    final vWidth = pSize.width;
    final vMiddle = pSize.height / 2;
    final vThick = math.max(pSize.height, 4.0);
    final vWall = Rect.fromLTWH(0, vMiddle - vThick / 2, vWidth, vThick);
    // L'ouverture perce le trait du mur
    pCanvas.drawRect(vWall, Paint()..color = gap);
    switch (kind) {
      case PlanItemKind.door:
        _leaf(pCanvas, Offset(0, vMiddle), vWidth, pLine, left: true);
      case PlanItemKind.doubleDoor:
        _leaf(pCanvas, Offset(0, vMiddle), vWidth / 2, pLine, left: true);
        _leaf(pCanvas, Offset(vWidth, vMiddle), vWidth / 2, pLine, left: false);
      case PlanItemKind.window:
        _glass(pCanvas, vWall, pLine);
      case PlanItemKind.frenchDoor:
        _glass(pCanvas, vWall, pLine);
        _leaf(pCanvas, Offset(0, vMiddle), vWidth, pLine, left: true);
      case PlanItemKind.bayWindow:
        _glass(pCanvas, vWall, pLine);
        for (var vAt = 1; vAt < 3; vAt++) {
          final vX = vWidth * vAt / 3;
          pCanvas.drawLine(Offset(vX, vWall.top), Offset(vX, vWall.bottom), pLine);
        }
      default:
        break;
    }
  }

  /// Battant et arc d'une porte, charnière en [pHinge], ouvrant vers le haut.
  void _leaf(Canvas pCanvas, Offset pHinge, double pLength, Paint pLine, {required bool left}) {
    pCanvas.drawLine(pHinge, Offset(pHinge.dx, pHinge.dy - pLength), pLine);
    pCanvas.drawArc(
      Rect.fromCircle(center: pHinge, radius: pLength),
      -math.pi / 2,
      left ? math.pi / 2 : -math.pi / 2,
      false,
      pLine,
    );
  }

  void _glass(Canvas pCanvas, Rect pWall, Paint pLine) {
    pCanvas.drawRect(pWall, Paint()..color = accent.withValues(alpha: 0.35));
    pCanvas.drawRect(pWall, pLine);
    pCanvas.drawLine(pWall.centerLeft, pWall.centerRight, pLine);
  }

  @override
  bool shouldRepaint(PlanItemPainter pOld) =>
      pOld.kind != kind ||
      pOld.fill != fill ||
      pOld.line != line ||
      pOld.accent != accent ||
      pOld.gap != gap;
}

/// Un élément à son échelle : dessin tourné par quarts de tour et nom éventuel au centre.
class PlanItemView extends StatelessWidget {
  const PlanItemView({super.key, required this.item, required this.scale, this.moving = false});

  final PlanItem item;

  /// Pixels par millimètre.
  final double scale;
  final bool moving;

  @override
  Widget build(BuildContext pContext) {
    final vScheme = Theme.of(pContext).colorScheme;
    final vOpening = item.kind.isOpening;

    return Stack(
      alignment: Alignment.center,
      clipBehavior: Clip.none,
      children: [
        SizedBox(
          width: item.footprintWidth * scale,
          height: item.footprintDepth * scale,
          child: RotatedBox(
            quarterTurns: item.rotation ~/ 90,
            child: SizedBox(
              width: item.width * scale,
              height: item.depth * scale,
              child: CustomPaint(
                painter: PlanItemPainter(
                  kind: item.kind,
                  fill: moving
                      ? vScheme.primaryContainer
                      : vScheme.onSurfaceVariant.withValues(alpha: 0.12),
                  line: vOpening ? vScheme.secondary : vScheme.onSurfaceVariant,
                  accent: vScheme.primary,
                  gap: vScheme.surface,
                ),
              ),
            ),
          ),
        ),
        if (item.label.isNotEmpty && !vOpening)
          Text(
            item.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(pContext).textTheme.labelSmall?.copyWith(fontSize: 9),
          ),
      ],
    );
  }
}
