import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/week_energy.dart';
import 'theme.dart';

/// Roue de la semaine : la part des clims (bleu) et du poêle (ambre) dans l'énergie de chauffage,
/// avec le total au centre. Rien à l'écran tant qu'aucune énergie n'est connue.
class WeekEnergyWheel extends StatelessWidget {
  const WeekEnergyWheel({super.key, required this.energy});

  final WeekEnergy energy;

  @override
  Widget build(BuildContext pContext) {
    if (!energy.isKnown) {
      return const SizedBox.shrink();
    }
    final vTexts = AppLocalizations.of(pContext);
    final vColors = HomeColors.of(pContext);
    final vKwh = NumberFormat('0', Localizations.localeOf(pContext).toString());
    final vClim = energy.climKwh ?? 0;
    final vStove = energy.stoveKwh ?? 0;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Semantics(
        label: vTexts.weekEnergyTitle,
        child: Row(
          children: [
            SizedBox(
              width: 120,
              height: 120,
              child: CustomPaint(
                painter: _WheelPainter(
                  climFraction: energy.climFraction,
                  clim: vColors.humidity,
                  stove: vColors.temperature,
                ),
                child: Center(
                  child: Text(
                    vTexts.weekEnergyTotal(vKwh.format(energy.totalKwh)),
                    key: const Key('week-energy-total'),
                    style: Theme.of(pContext).textTheme.titleMedium,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(vTexts.weekEnergyTitle, style: Theme.of(pContext).textTheme.titleSmall),
                  const SizedBox(height: 8),
                  _Legend(
                    key: const Key('week-energy-clim'),
                    color: vColors.humidity,
                    text: vTexts.weekEnergyClim(vKwh.format(vClim)),
                  ),
                  _Legend(
                    key: const Key('week-energy-stove'),
                    color: vColors.temperature,
                    text: vTexts.weekEnergyStove(vKwh.format(vStove)),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend({super.key, required this.color, required this.text});

  final Color color;
  final String text;

  @override
  Widget build(BuildContext pContext) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 2),
    child: Row(
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 8),
        Flexible(child: Text(text)),
      ],
    ),
  );
}

class _WheelPainter extends CustomPainter {
  const _WheelPainter({required this.climFraction, required this.clim, required this.stove});

  final double climFraction;
  final Color clim;
  final Color stove;

  @override
  void paint(Canvas pCanvas, Size pSize) {
    const vStroke = 14.0;
    final vRect = Rect.fromLTWH(
      vStroke / 2,
      vStroke / 2,
      pSize.width - vStroke,
      pSize.height - vStroke,
    );
    final vPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = vStroke;
    const vStart = -math.pi / 2;
    final vClimSweep = 2 * math.pi * climFraction;
    pCanvas.drawArc(vRect, vStart, vClimSweep, false, vPaint..color = clim);
    pCanvas.drawArc(
      vRect,
      vStart + vClimSweep,
      2 * math.pi - vClimSweep,
      false,
      vPaint..color = stove,
    );
  }

  @override
  bool shouldRepaint(_WheelPainter pOld) =>
      pOld.climFraction != climFraction || pOld.clim != clim || pOld.stove != stove;
}
