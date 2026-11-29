import 'dart:ui';

/// Trace un segment en pointillés de [pFrom] à [pTo] : pour un trou dans une courbe, où l'on ne
/// sait pas ce qui s'est passé.
void drawDashedLine(
  Canvas pCanvas,
  Offset pFrom,
  Offset pTo,
  Paint pPaint, {
  double pDash = 6,
  double pSpace = 4,
}) {
  final vLength = (pTo - pFrom).distance;
  if (vLength == 0) {
    return;
  }
  final vDirection = (pTo - pFrom) / vLength;
  var vAt = 0.0;
  while (vAt < vLength) {
    final vEnd = vAt + pDash < vLength ? vAt + pDash : vLength;
    pCanvas.drawLine(pFrom + vDirection * vAt, pFrom + vDirection * vEnd, pPaint);
    vAt += pDash + pSpace;
  }
}
