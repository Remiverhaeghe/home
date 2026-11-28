import 'package:flutter/material.dart';

/// Courbe de températures d'une sonde, avec en option celle d'un capteur de la même pièce en
/// trait plus fin pour comparer.
class ProbeChart extends StatelessWidget {
  const ProbeChart({super.key, required this.probe, this.overlay = const [], this.height = 160});

  final List<({DateTime at, double temp})> probe;
  final List<({DateTime at, double temp})> overlay;
  final double height;

  @override
  Widget build(BuildContext pContext) {
    final vScheme = Theme.of(pContext).colorScheme;

    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(
        painter: _ProbePainter(
          probe: probe,
          overlay: overlay,
          probeColor: vScheme.primary,
          overlayColor: vScheme.tertiary,
          gridColor: vScheme.outlineVariant,
        ),
      ),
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
  });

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
      final vPath = Path()..moveTo(point(pSeries.first).dx, point(pSeries.first).dy);
      for (final vR in pSeries.skip(1)) {
        vPath.lineTo(point(vR).dx, point(vR).dy);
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
  }

  @override
  bool shouldRepaint(_ProbePainter pOld) =>
      pOld.probe != probe || pOld.overlay != overlay || pOld.probeColor != probeColor;
}
