import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/heat_field.dart';
import '../logic/room_day_dial.dart';
import 'units_scope.dart';

/// Anneau de 24 segments, minuit en haut : chaque heure prend la couleur de sa température
/// moyenne, l'heure en cours est cerclée. Au centre, le plus bas et le plus haut de la journée.
class RoomDayDial extends StatelessWidget {
  const RoomDayDial({super.key, required this.dial, this.size = 220});

  final DayDial dial;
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
              empty: Theme.of(pContext).colorScheme.surfaceContainerHighest,
              mark: Theme.of(pContext).colorScheme.onSurface,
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
  const _DialPainter({required this.dial, required this.empty, required this.mark});

  final DayDial dial;
  final Color empty;
  final Color mark;

  @override
  void paint(Canvas pCanvas, Size pSize) {
    final vWidth = pSize.width * 0.16;
    final vRect = Rect.fromCircle(
      center: pSize.center(Offset.zero),
      radius: pSize.width / 2 - vWidth / 2 - 2,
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

  @override
  bool shouldRepaint(_DialPainter pOld) =>
      pOld.dial != dial || pOld.empty != empty || pOld.mark != mark;
}
