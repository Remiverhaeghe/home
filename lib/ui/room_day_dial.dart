import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/heat_field.dart';
import '../logic/room_day_dial.dart';
import 'units_scope.dart';

/// Liseré du jour, entre lever et coucher du soleil.
const dialSunColor = Color(0xFFFFB300);

/// Liseré des heures creuses.
const dialCheapColor = Color(0xFF43A047);

/// Anneau de 24 segments, minuit en haut : chaque heure prend la couleur de sa température
/// moyenne, l'heure en cours est cerclée, et les heures 00, 03… 21 sont écrites à l'intérieur.
/// Au centre, le plus bas et le plus haut de la journée.
class RoomDayDial extends StatelessWidget {
  const RoomDayDial({super.key, required this.dial, this.marks, this.size = 220});

  final DayDial dial;

  /// Heures creuses et soleil ; sans eux, le cadran garde ses seules températures.
  final DialMarks? marks;
  final double size;

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vUnits = UnitsScope.of(pContext);
    final vTheme = Theme.of(pContext).textTheme;
    final vLow = dial.lowest;
    final vHigh = dial.highest;

    return Semantics(
      label: vLow == null || vHigh == null
          ? vTexts.roomDialEmpty
          : vTexts.roomDialLabel(vUnits.temp(vLow), vUnits.temp(vHigh)),
      excludeSemantics: true,
      child: Center(
        child: SizedBox(
          key: const Key('room-dial'),
          width: size,
          height: size,
          child: CustomPaint(
            painter: _DialPainter(
              dial: dial,
              marks: marks,
              sun: dialSunColor,
              cheap: dialCheapColor,
              empty: Theme.of(pContext).colorScheme.surfaceContainerHighest,
              mark: Theme.of(pContext).colorScheme.onSurface,
              hourStyle: vTheme.labelSmall!.copyWith(
                color: Theme.of(pContext).colorScheme.onSurfaceVariant,
                fontSize: size / 20,
              ),
            ),
            child: Center(
              child: vLow == null || vHigh == null
                  ? Text(vTexts.roomDialEmpty, style: vTheme.labelSmall)
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(vUnits.temp(vHigh), style: vTheme.titleMedium),
                        Text(vUnits.temp(vLow), style: vTheme.bodyMedium),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DialPainter extends CustomPainter {
  const _DialPainter({
    required this.dial,
    required this.marks,
    required this.sun,
    required this.cheap,
    required this.empty,
    required this.mark,
    required this.hourStyle,
  });

  final DayDial dial;
  final DialMarks? marks;
  final Color sun;
  final Color cheap;
  final Color empty;
  final Color mark;
  final TextStyle hourStyle;

  /// Une heure écrite toutes les trois heures, de 00 à 21.
  static const labelEvery = 3;

  @override
  void paint(Canvas pCanvas, Size pSize) {
    final vWidth = pSize.width * 0.16;
    // Un liseré extérieur garde la place des repères : heures creuses et jour
    final vEdge = marks == null || marks!.isEmpty ? 0.0 : pSize.width * 0.05;
    final vRect = Rect.fromCircle(
      center: pSize.center(Offset.zero),
      radius: pSize.width / 2 - vWidth / 2 - 2 - vEdge,
    );
    const vStep = 2 * math.pi / 24;
    for (var vHour = 0; vHour < 24; vHour++) {
      final vTemp = dial.hours[vHour];
      final vPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = vWidth
        ..color = vTemp == null ? empty : Color(heatRampColor(vTemp));
      pCanvas.drawArc(vRect, -math.pi / 2 + vHour * vStep + 0.02, vStep - 0.04, false, vPaint);
    }
    _marks(pCanvas, pSize, vEdge);
    _hours(pCanvas, pSize, vRect.width / 2 - vWidth / 2);
    final vNow = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..color = mark;
    pCanvas.drawArc(
      vRect.inflate(vWidth / 2 + 1),
      -math.pi / 2 + dial.currentHour * vStep,
      vStep,
      false,
      vNow,
    );
  }

  /// Heures écrites juste à l'intérieur de l'anneau, minuit en haut.
  void _hours(Canvas pCanvas, Size pSize, double pInner) {
    final vCenter = pSize.center(Offset.zero);
    final vRadius = pInner - hourStyle.fontSize! * 0.9;
    for (var vHour = 0; vHour < 24; vHour += labelEvery) {
      final vText = TextPainter(
        text: TextSpan(text: vHour.toString().padLeft(2, '0'), style: hourStyle),
        textDirection: TextDirection.ltr,
      )..layout();
      final vAngle = -math.pi / 2 + vHour * 2 * math.pi / 24;
      final vAt = vCenter + Offset(math.cos(vAngle), math.sin(vAngle)) * vRadius;
      vText.paint(pCanvas, vAt - Offset(vText.width / 2, vText.height / 2));
      vText.dispose();
    }
  }

  /// Liseré extérieur : le jour en ambre, les heures creuses en vert juste en dessous.
  void _marks(Canvas pCanvas, Size pSize, double pEdge) {
    final vMarks = marks;
    if (vMarks == null || vMarks.isEmpty) {
      return;
    }
    final vThin = pEdge * 0.4;
    final vCenter = pSize.center(Offset.zero);
    final vOuter = Rect.fromCircle(center: vCenter, radius: pSize.width / 2 - vThin / 2 - 1);
    final vInner = Rect.fromCircle(center: vCenter, radius: pSize.width / 2 - vThin * 1.5 - 2);
    const vHour = 2 * math.pi / 24;
    if (vMarks.hasSun) {
      var vSpan = (vMarks.sunset! - vMarks.sunrise!) * vHour;
      if (vSpan < 0) {
        vSpan += 2 * math.pi;
      }
      pCanvas.drawArc(
        vOuter,
        -math.pi / 2 + vMarks.sunrise! * vHour,
        vSpan,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = vThin
          ..color = sun,
      );
    }
    for (var vAt = 0; vAt < 24; vAt++) {
      if (vMarks.cheap[vAt]) {
        pCanvas.drawArc(
          vInner,
          -math.pi / 2 + vAt * vHour,
          vHour,
          false,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = vThin
            ..color = cheap,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_DialPainter pOld) =>
      pOld.dial != dial ||
      pOld.marks != marks ||
      pOld.empty != empty ||
      pOld.mark != mark ||
      pOld.hourStyle != hourStyle;
}
