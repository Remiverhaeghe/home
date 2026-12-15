import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/reading.dart';
import '../logic/typical_day.dart';
import 'axis_frame.dart';
import 'dashboard_title.dart';
import 'units_scope.dart';

/// Journée type d'un capteur : la température moyenne de chaque heure, en semaine et le week-end.
class TypicalDaySection extends StatelessWidget {
  const TypicalDaySection({super.key, required this.readings, required this.now});

  final List<Reading> readings;
  final DateTime now;

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vTheme = Theme.of(pContext);
    final vScheme = vTheme.colorScheme;
    final vTypical = typicalDay(readings, now);
    final vValues = vTypical == null
        ? const <double>[]
        : [
            if (vTypical.hasWeekday) ...vTypical.weekday.whereType<double>(),
            if (vTypical.hasWeekend) ...vTypical.weekend.whereType<double>(),
          ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 16),
        DashboardTitle(icon: Icons.today, text: vTexts.typicalTitle),
        const SizedBox(height: 8),
        if (vTypical == null || vValues.isEmpty)
          Text(vTexts.typicalNone, key: const Key('typical-none'))
        else ...[
          Row(
            children: [
              Icon(Icons.circle, size: 12, color: vScheme.primary),
              const SizedBox(width: 4),
              Icon(Icons.circle, size: 12, color: vScheme.secondary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  vTexts.typicalLegend(vTypical.weekdayDays, vTypical.weekendDays),
                  key: const Key('typical-legend'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Semantics(
            container: true,
            label: vTexts.typicalChartLabel,
            child: AxisFrame(
              height: 140,
              left: scaleLabels(
                pMin: vValues.reduce((pA, pB) => pA < pB ? pA : pB),
                pMax: vValues.reduce((pA, pB) => pA > pB ? pA : pB),
                pFormat: UnitsScope.of(pContext).temp,
              ),
              bottom: const ['0 h', '12 h', '23 h'],
              child: CustomPaint(
                key: const Key('typical-chart'),
                painter: TypicalDayPainter(
                  weekday: vTypical.hasWeekday ? vTypical.weekday : const [],
                  weekend: vTypical.hasWeekend ? vTypical.weekend : const [],
                  weekdayColor: vScheme.primary,
                  weekendColor: vScheme.secondary,
                  grid: vScheme.outlineVariant,
                ),
                size: Size.infinite,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// Deux courbes sur 24 heures, sur une échelle commune ; une heure sans moyenne coupe le trait.
class TypicalDayPainter extends CustomPainter {
  TypicalDayPainter({
    required this.weekday,
    required this.weekend,
    required this.weekdayColor,
    required this.weekendColor,
    required this.grid,
  });

  final List<double?> weekday;
  final List<double?> weekend;
  final Color weekdayColor;
  final Color weekendColor;
  final Color grid;

  @override
  void paint(Canvas pCanvas, Size pSize) {
    final vAll = [...weekday, ...weekend].whereType<double>().toList();
    if (vAll.isEmpty) {
      return;
    }
    final vMin = vAll.reduce((pA, pB) => pA < pB ? pA : pB);
    final vMax = vAll.reduce((pA, pB) => pA > pB ? pA : pB);
    final vGrid = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (var vRow = 0; vRow <= 4; vRow++) {
      final vY = pSize.height * vRow / 4;
      pCanvas.drawLine(Offset(0, vY), Offset(pSize.width, vY), vGrid);
    }
    for (final (vSeries, vColor) in [(weekend, weekendColor), (weekday, weekdayColor)]) {
      final vPath = Path();
      var vPen = false;
      for (var vHour = 0; vHour < vSeries.length; vHour++) {
        final vValue = vSeries[vHour];
        if (vValue == null) {
          vPen = false;
          continue;
        }
        final vX = pSize.width * vHour / 23;
        final vShare = vMax == vMin ? 0.5 : (vValue - vMin) / (vMax - vMin);
        final vY = pSize.height * (1 - 0.1 - 0.8 * vShare);
        if (vPen) {
          vPath.lineTo(vX, vY);
        } else {
          vPath.moveTo(vX, vY);
          vPen = true;
        }
      }
      pCanvas.drawPath(
        vPath,
        Paint()
          ..color = vColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..strokeJoin = StrokeJoin.round
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(TypicalDayPainter pOld) =>
      pOld.weekday != weekday ||
      pOld.weekend != weekend ||
      pOld.weekdayColor != weekdayColor ||
      pOld.weekendColor != weekendColor;
}
