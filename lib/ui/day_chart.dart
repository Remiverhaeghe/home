import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/climate_stats.dart';
import '../logic/series_summary.dart';
import 'axis_frame.dart';
import 'theme.dart';
import 'units_scope.dart';

/// Courbes des moyennes par jour : température en ambre, humidité en bleu. Chaque courbe est
/// ramenée à sa propre échelle (de son minimum à son maximum), pour que la forme se lise même
/// quand la température varie de deux degrés et l'humidité de trente points.
class DayChart extends StatefulWidget {
  const DayChart({super.key, required this.days, required this.semanticLabel});

  final List<DayAverage> days;
  final String semanticLabel;

  @override
  State<DayChart> createState() => _DayChartState();
}

class _DayChartState extends State<DayChart> {
  /// Jour montré par le curseur.
  int? _picked;

  List<DayAverage> get days => widget.days;
  String get semanticLabel => widget.semanticLabel;

  void _pick(double pDx, double pWidth) {
    if (days.length < 2 || pWidth <= 0) {
      return;
    }
    setState(() => _picked = ((pDx / pWidth).clamp(0.0, 1.0) * (days.length - 1)).round());
  }

  @override
  Widget build(BuildContext pContext) {
    final vColors = HomeColors.of(pContext);
    final vUnits = UnitsScope.of(pContext);
    final vTexts = AppLocalizations.of(pContext);
    final vDate = DateFormat.MMMd(Localizations.localeOf(pContext).toString());
    final vTemps = days.map((pDay) => pDay.temp);
    final vHumidities = days.map((pDay) => pDay.humidity);
    double lowest(Iterable<double> pValues) => pValues.reduce((pA, pB) => pA < pB ? pA : pB);
    double highest(Iterable<double> pValues) => pValues.reduce((pA, pB) => pA > pB ? pA : pB);
    final vDates = [
      if (days.isNotEmpty) vDate.format(days.first.day),
      if (days.length > 2) vDate.format(days[days.length ~/ 2].day),
      if (days.length > 1) vDate.format(days.last.day),
    ];

    final vSummary = summarizeSeries([for (final vDay in days) vDay.temp]);
    final vDescription = vSummary == null
        ? semanticLabel
        : '$semanticLabel. ${vSummary.isFlat ? vTexts.chartSummaryFlat(vUnits.temp(vSummary.last)) : vTexts.chartSummary(vUnits.temp(vSummary.low), vDate.format(days[vSummary.lowIndex].day), vUnits.temp(vSummary.high), vDate.format(days[vSummary.highIndex].day), vUnits.temp(vSummary.last))}';

    final vPicked = _picked != null && _picked! < days.length ? days[_picked!] : null;
    final vReadout = vPicked == null
        ? vTexts.chartTouchHint
        : vTexts.chartDayReadout(
            vDate.format(vPicked.day),
            vUnits.temp(vPicked.temp),
            vTexts.humidityValue(vPicked.humidity.round().toString()),
          );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          vReadout,
          key: const Key('chart-readout'),
          style: Theme.of(pContext).textTheme.labelMedium,
        ),
        Semantics(
          container: true,
          label: vDescription,
          child: AxisFrame(
            height: 160,
            left: days.isEmpty
                ? const []
                : scaleLabels(
                    pMin: lowest(vTemps),
                    pMax: highest(vTemps),
                    pFormat: vUnits.temp,
                    pColor: vColors.temperature,
                  ),
            right: days.isEmpty
                ? const []
                : scaleLabels(
                    pMin: lowest(vHumidities),
                    pMax: highest(vHumidities),
                    pFormat: (pValue) => vTexts.humidityValue(pValue.round().toString()),
                    pColor: vColors.humidity,
                  ),
            bottom: vDates,
            child: LayoutBuilder(
              builder: (pContext, pBox) => GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapDown: (pDetails) => _pick(pDetails.localPosition.dx, pBox.maxWidth),
                onHorizontalDragUpdate: (pDetails) =>
                    _pick(pDetails.localPosition.dx, pBox.maxWidth),
                child: CustomPaint(
                  painter: DayChartPainter(
                    days: days,
                    temperature: vColors.temperature,
                    humidity: vColors.humidity,
                    grid: Theme.of(pContext).colorScheme.outlineVariant,
                    picked: _picked,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class DayChartPainter extends CustomPainter {
  DayChartPainter({
    required this.days,
    required this.temperature,
    required this.humidity,
    required this.grid,
    this.picked,
  });

  /// Position du jour choisi, null sans curseur.
  final int? picked;
  final List<DayAverage> days;
  final Color temperature;
  final Color humidity;
  final Color grid;

  /// Position d'une valeur entre [pMin] et [pMax], de 0 (bas) à 1 (haut). Au milieu quand toutes
  /// les valeurs sont égales.
  static double scaled(double pValue, double pMin, double pMax) =>
      pMax == pMin ? 0.5 : (pValue - pMin) / (pMax - pMin);

  Path _line(Size pSize, List<double> pValues) {
    final vMin = pValues.reduce((pA, pB) => pA < pB ? pA : pB);
    final vMax = pValues.reduce((pA, pB) => pA > pB ? pA : pB);
    final rPath = Path();
    for (var vAt = 0; vAt < pValues.length; vAt++) {
      final vX = pValues.length == 1 ? pSize.width / 2 : pSize.width * vAt / (pValues.length - 1);
      final vY = pSize.height * (1 - 0.1 - 0.8 * scaled(pValues[vAt], vMin, vMax));
      if (vAt == 0) {
        rPath.moveTo(vX, vY);
      } else {
        rPath.lineTo(vX, vY);
      }
    }

    return rPath;
  }

  @override
  void paint(Canvas pCanvas, Size pSize) {
    if (days.isEmpty) {
      return;
    }
    final vGrid = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (var vRow = 0; vRow <= 4; vRow++) {
      final vY = pSize.height * vRow / 4;
      pCanvas.drawLine(Offset(0, vY), Offset(pSize.width, vY), vGrid);
    }
    final vPicked = picked;
    if (vPicked != null && vPicked < days.length) {
      final vX = days.length == 1 ? pSize.width / 2 : pSize.width * vPicked / (days.length - 1);
      pCanvas.drawLine(
        Offset(vX, 0),
        Offset(vX, pSize.height),
        Paint()
          ..color = grid
          ..strokeWidth = 1.5,
      );
    }
    for (final (vValues, vColor) in [
      (days.map((pDay) => pDay.humidity).toList(), humidity),
      (days.map((pDay) => pDay.temp).toList(), temperature),
    ]) {
      pCanvas.drawPath(
        _line(pSize, vValues),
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
  bool shouldRepaint(DayChartPainter pOld) =>
      pOld.days != days ||
      pOld.temperature != temperature ||
      pOld.humidity != humidity ||
      pOld.grid != grid ||
      pOld.picked != picked;
}
