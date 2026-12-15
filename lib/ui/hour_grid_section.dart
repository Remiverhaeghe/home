import 'package:flutter/material.dart';
import 'package:intl/intl.dart' hide TextDirection;

import '../l10n/gen/app_localizations.dart';
import '../logic/hour_grid.dart';
import '../logic/reading.dart';
import 'dashboard_title.dart';
import 'theme.dart';
import 'units_scope.dart';

/// Carte de chaleur d'un capteur : une ligne par jour, une colonne par heure, bleu (frais) à ambre
/// (chaud) selon la température moyenne de l'heure ; les heures sans relevé restent vides.
class HourGridSection extends StatelessWidget {
  const HourGridSection({super.key, required this.readings, required this.now});

  final List<Reading> readings;
  final DateTime now;

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vTheme = Theme.of(pContext);
    final vGrid = hourGrid(readings, now);
    final vUnits = UnitsScope.of(pContext);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 16),
        DashboardTitle(icon: Icons.grid_on, text: vTexts.hourGridTitle),
        const SizedBox(height: 8),
        if (vGrid.isEmpty)
          Text(vTexts.hourGridNone, key: const Key('hour-grid-none'))
        else ...[
          Semantics(
            label: vTexts.hourGridSummary(
              vUnits.temp(vGrid.min),
              vUnits.temp(vGrid.max),
              vGrid.rows.length,
            ),
            child: ExcludeSemantics(
              child: SizedBox(
                key: const Key('hour-grid'),
                height: vGrid.rows.length * 8.0 + 18,
                width: double.infinity,
                child: CustomPaint(
                  painter: _GridPainter(
                    grid: vGrid,
                    cold: HomeColors.of(pContext).humidity,
                    warm: HomeColors.of(pContext).temperature,
                    empty: vTheme.colorScheme.surfaceContainerHighest,
                    label: vTheme.textTheme.labelSmall ?? const TextStyle(fontSize: 10),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            vTexts.hourGridRange(
              vUnits.temp(vGrid.min),
              vUnits.temp(vGrid.max),
              DateFormat.MMMd(
                Localizations.localeOf(pContext).toString(),
              ).format(vGrid.rows.first.day),
            ),
            style: vTheme.textTheme.bodySmall,
          ),
        ],
      ],
    );
  }
}

class _GridPainter extends CustomPainter {
  _GridPainter({
    required this.grid,
    required this.cold,
    required this.warm,
    required this.empty,
    required this.label,
  });

  final HourGrid grid;
  final Color cold;
  final Color warm;
  final Color empty;
  final TextStyle label;

  @override
  void paint(Canvas pCanvas, Size pSize) {
    const vTop = 18.0;
    final vCell = pSize.width / 24;
    final vRowHeight = (pSize.height - vTop) / grid.rows.length;
    final vSpan = grid.max - grid.min;
    for (var vHour = 0; vHour < 24; vHour += 6) {
      final vPainter = TextPainter(
        text: TextSpan(text: '$vHour h', style: label),
        textDirection: TextDirection.ltr,
      )..layout();
      vPainter.paint(pCanvas, Offset(vHour * vCell, 0));
    }
    for (var vRow = 0; vRow < grid.rows.length; vRow++) {
      for (var vHour = 0; vHour < 24; vHour++) {
        final vValue = grid.rows[vRow].hours[vHour];
        final vShare = vValue == null ? 0.0 : (vSpan <= 0 ? 0.5 : (vValue - grid.min) / vSpan);
        final vPaint = Paint()..color = vValue == null ? empty : Color.lerp(cold, warm, vShare)!;
        pCanvas.drawRect(
          Rect.fromLTWH(vHour * vCell, vTop + vRow * vRowHeight, vCell - 0.5, vRowHeight - 0.5),
          vPaint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_GridPainter pOld) => pOld.grid != grid;
}
