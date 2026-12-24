import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/reading_gaps.dart';
import 'axis_frame.dart';
import 'dashed_line.dart';
import 'units_scope.dart';

/// Courbe de températures d'une sonde, avec en option celle d'un capteur de la même pièce en
/// trait plus fin pour comparer.
class ProbeChart extends StatefulWidget {
  const ProbeChart({super.key, required this.probe, this.overlay = const [], this.height = 160});

  final List<({DateTime at, double temp})> probe;
  final List<({DateTime at, double temp})> overlay;
  final double height;

  @override
  State<ProbeChart> createState() => _ProbeChartState();
}

class _ProbeChartState extends State<ProbeChart> {
  /// Relevé montré par le curseur : celui de la courbe le plus proche du doigt.
  ({DateTime at, double temp})? _picked;

  List<({DateTime at, double temp})> get probe => widget.probe;
  List<({DateTime at, double temp})> get overlay => widget.overlay;
  double get height => widget.height;

  void _pick(double pDx, double pWidth) {
    if (probe.length < 2 || pWidth <= 0) {
      return;
    }
    final vAll = [...probe, ...overlay];
    final vStart = vAll
        .map((pR) => pR.at.millisecondsSinceEpoch)
        .reduce((pA, pB) => pA < pB ? pA : pB);
    final vEnd = vAll
        .map((pR) => pR.at.millisecondsSinceEpoch)
        .reduce((pA, pB) => pA > pB ? pA : pB);
    final vTarget = vStart + (vEnd - vStart) * (pDx / pWidth).clamp(0.0, 1.0);
    var vBest = probe.first;
    for (final vReading in probe) {
      if ((vReading.at.millisecondsSinceEpoch - vTarget).abs() <
          (vBest.at.millisecondsSinceEpoch - vTarget).abs()) {
        vBest = vReading;
      }
    }
    setState(() => _picked = vBest);
  }

  @override
  Widget build(BuildContext pContext) {
    final vScheme = Theme.of(pContext).colorScheme;
    final vUnits = UnitsScope.of(pContext);
    final vAll = [...probe, ...overlay];
    var vMin = 0.0;
    var vMax = 0.0;
    final vBottom = <String>[];
    if (vAll.length >= 2) {
      vMin = vAll.map((pR) => pR.temp).reduce((pA, pB) => pA < pB ? pA : pB);
      vMax = vAll.map((pR) => pR.temp).reduce((pA, pB) => pA > pB ? pA : pB);
      // Même élargissement que le tracé, pour que les graduations disent la vérité
      if (vMax - vMin < 1) {
        vMin -= 0.5;
        vMax += 0.5;
      }
      final vFirst = vAll.map((pR) => pR.at).reduce((pA, pB) => pA.isBefore(pB) ? pA : pB);
      final vLast = vAll.map((pR) => pR.at).reduce((pA, pB) => pA.isAfter(pB) ? pA : pB);
      final vLocale = Localizations.localeOf(pContext).toString();
      final vShort = vLast.difference(vFirst) <= const Duration(hours: 36);
      String stamp(DateTime pAt) =>
          vShort ? vUnits.time(pAt) : '${DateFormat.MMMd(vLocale).format(pAt)} ${vUnits.time(pAt)}';
      vBottom.addAll([stamp(vFirst), stamp(vLast)]);
    }

    final vTexts = AppLocalizations.of(pContext);
    final vLocale = Localizations.localeOf(pContext).toString();
    final vPicked = _picked;
    final vReadout = vPicked == null || !probe.contains(vPicked)
        ? vTexts.chartTouchHint
        : vTexts.chartReadout(
            '${DateFormat.MMMd(vLocale).format(vPicked.at)} ${vUnits.time(vPicked.at)}',
            vUnits.temp(vPicked.temp),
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
          label: vAll.length < 2
              ? null
              : vTexts.probeChartLabel(vAll.length, vUnits.temp(vMin), vUnits.temp(vMax)),
          child: AxisFrame(
            height: height,
            left: vAll.length < 2
                ? const []
                : scaleLabels(pMin: vMin, pMax: vMax, pFormat: vUnits.temp, pBottom: 0, pTop: 1),
            bottom: vBottom,
            child: LayoutBuilder(
              builder: (pContext, pBox) => GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapDown: (pDetails) => _pick(pDetails.localPosition.dx, pBox.maxWidth),
                onHorizontalDragUpdate: (pDetails) =>
                    _pick(pDetails.localPosition.dx, pBox.maxWidth),
                child: CustomPaint(
                  painter: _ProbePainter(
                    probe: probe,
                    overlay: overlay,
                    probeColor: vScheme.primary,
                    overlayColor: vScheme.tertiary,
                    gridColor: vScheme.outlineVariant,
                    picked: vPicked,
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

class _ProbePainter extends CustomPainter {
  _ProbePainter({
    required this.probe,
    required this.overlay,
    required this.probeColor,
    required this.overlayColor,
    required this.gridColor,
    this.picked,
  });

  final ({DateTime at, double temp})? picked;
  final List<({DateTime at, double temp})> probe;
  final List<({DateTime at, double temp})> overlay;
  final Color probeColor;
  final Color overlayColor;
  final Color gridColor;

  @override
  void paint(Canvas pCanvas, Size pSize) {
    final vAll = [...probe, ...overlay];
    final vBorder = Paint()
      ..color = gridColor
      ..style = PaintingStyle.stroke;
    pCanvas.drawRect(Offset.zero & pSize, vBorder);
    if (vAll.length < 2) {
      return;
    }
    final vStart = vAll
        .map((pR) => pR.at.millisecondsSinceEpoch)
        .reduce((pA, pB) => pA < pB ? pA : pB);
    final vEnd = vAll
        .map((pR) => pR.at.millisecondsSinceEpoch)
        .reduce((pA, pB) => pA > pB ? pA : pB);
    var vMin = vAll.map((pR) => pR.temp).reduce((pA, pB) => pA < pB ? pA : pB);
    var vMax = vAll.map((pR) => pR.temp).reduce((pA, pB) => pA > pB ? pA : pB);
    if (vMax - vMin < 1) {
      vMin -= 0.5;
      vMax += 0.5;
    }
    final vSpan = (vEnd - vStart) == 0 ? 1 : (vEnd - vStart);
    Offset point(({DateTime at, double temp}) pR) => Offset(
      (pR.at.millisecondsSinceEpoch - vStart) / vSpan * pSize.width,
      pSize.height - (pR.temp - vMin) / (vMax - vMin) * pSize.height,
    );
    void line(List<({DateTime at, double temp})> pSeries, Color pColor, double pWidth) {
      if (pSeries.length < 2) {
        return;
      }
      final vGaps = gapSegments([for (final vR in pSeries) vR.at]);
      final vFirst = point(pSeries.first);
      final vPath = Path()..moveTo(vFirst.dx, vFirst.dy);
      for (var vAt = 1; vAt < pSeries.length; vAt++) {
        final vTo = point(pSeries[vAt]);
        if (vGaps.contains(vAt)) {
          // Un trou : on ne sait pas ce qui s'est passé, le trait est pâle et en pointillés
          drawDashedLine(
            pCanvas,
            point(pSeries[vAt - 1]),
            vTo,
            Paint()
              ..color = pColor.withValues(alpha: 0.5)
              ..strokeWidth = pWidth,
          );
          vPath.moveTo(vTo.dx, vTo.dy);
        } else {
          vPath.lineTo(vTo.dx, vTo.dy);
        }
      }
      pCanvas.drawPath(
        vPath,
        Paint()
          ..color = pColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = pWidth,
      );
    }

    line(overlay, overlayColor, 1.5);
    line(probe, probeColor, 2.5);
    final vPicked = picked;
    if (vPicked != null) {
      final vSpot = point(vPicked);
      pCanvas
        ..drawLine(
          Offset(vSpot.dx, 0),
          Offset(vSpot.dx, pSize.height),
          Paint()
            ..color = gridColor
            ..strokeWidth = 1.5,
        )
        ..drawCircle(vSpot, 5, Paint()..color = probeColor);
    }
  }

  @override
  bool shouldRepaint(_ProbePainter pOld) =>
      pOld.probe != probe ||
      pOld.overlay != overlay ||
      pOld.probeColor != probeColor ||
      pOld.picked != picked;
}
