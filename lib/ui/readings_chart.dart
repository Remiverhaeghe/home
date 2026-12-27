import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/chart_scale.dart';
import '../logic/chart_series.dart';
import '../logic/reading.dart';
import '../logic/units.dart';
import 'axis_frame.dart';
import 'theme.dart';
import 'units_scope.dart';

/// Courbe détaillée d'un capteur, pour l'analyse : durée au choix (24 h, 7 jours, 30 jours, tout),
/// vraies valeurs sur deux axes, bande du minimum au maximum de chaque paquet de relevés, trous
/// laissés vides, température extérieure en pointillés, valeurs lues au toucher et bilan.
class ReadingsChart extends StatefulWidget {
  const ReadingsChart({
    super.key,
    required this.readings,
    this.outdoor = const [],
    this.clim = const [],
  });

  final List<Reading> readings;

  /// Relevés extérieurs à superposer ; vides sans météo.
  final List<Reading> outdoor;

  /// Relevés de la clim dans les trous du capteur ; tracés en pointillés, sur la même échelle.
  final List<Reading> clim;

  @override
  State<ReadingsChart> createState() => _ReadingsChartState();
}

class _ReadingsChartState extends State<ReadingsChart> {
  ChartSpan _span = ChartSpan.week;
  bool _showOutdoor = false;
  int? _picked;

  /// Fenêtre choisie par pincement ; null tant qu'on n'a pas zoomé.
  ({DateTime from, DateTime to})? _zoom;
  ({DateTime from, DateTime to})? _gestureBase;
  double _gestureStartFocus = 0;

  final _pointers = <int, Offset>{};
  double _pinchStartDistance = 0;

  void _pointerDown(
    PointerDownEvent pEvent,
    double pWidth,
    ({DateTime from, DateTime to}) pWindow,
  ) {
    _pointers[pEvent.pointer] = pEvent.localPosition;
    if (_pointers.length == 2 && pWidth > 0) {
      final vTwo = _pointers.values.toList();
      _pinchStartDistance = (vTwo[0].dx - vTwo[1].dx).abs();
      _gestureBase = (from: pWindow.from, to: pWindow.to);
      _gestureStartFocus = (((vTwo[0].dx + vTwo[1].dx) / 2) / pWidth).clamp(0.0, 1.0);
    }
  }

  void _pointerMove(PointerMoveEvent pEvent, double pWidth) {
    if (!_pointers.containsKey(pEvent.pointer)) {
      return;
    }
    _pointers[pEvent.pointer] = pEvent.localPosition;
    final vBase = _gestureBase;
    final vFull = chartWindow(widget.readings, _span);
    if (_pointers.length != 2 || vBase == null || vFull == null || pWidth <= 0) {
      return;
    }
    final vTwo = _pointers.values.toList();
    final vDistance = (vTwo[0].dx - vTwo[1].dx).abs();
    if (_pinchStartDistance < 24 || vDistance < 1) {
      return;
    }
    setState(() {
      _zoom = zoomWindow(
        pFullFrom: vFull.from,
        pFullTo: vFull.to,
        pBaseFrom: vBase.from,
        pBaseTo: vBase.to,
        pScale: vDistance / _pinchStartDistance,
        pStartFocus: _gestureStartFocus,
        pFocus: (((vTwo[0].dx + vTwo[1].dx) / 2) / pWidth).clamp(0.0, 1.0),
      );
      _picked = null;
    });
  }

  void _pointerEnd(PointerEvent pEvent) => _pointers.remove(pEvent.pointer);

  String _spanLabel(AppLocalizations pTexts, ChartSpan pSpan) => switch (pSpan) {
    ChartSpan.day => pTexts.chartSpanDay,
    ChartSpan.week => pTexts.chartSpanWeek,
    ChartSpan.month => pTexts.chartSpanMonth,
    ChartSpan.all => pTexts.chartSpanAll,
  };

  void _pick(double pDx, double pWidth, DateTime pFrom, DateTime pTo, List<ChartPoint> pPoints) {
    if (pPoints.isEmpty || pWidth <= 0) {
      return;
    }
    final vTarget = pFrom.add(
      Duration(milliseconds: (pTo.difference(pFrom).inMilliseconds * (pDx / pWidth)).round()),
    );
    var vBest = 0;
    for (var vAt = 1; vAt < pPoints.length; vAt++) {
      if (pPoints[vAt].at.difference(vTarget).abs() < pPoints[vBest].at.difference(vTarget).abs()) {
        vBest = vAt;
      }
    }
    setState(() => _picked = vBest);
  }

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vUnits = UnitsScope.of(pContext);
    final vColors = HomeColors.of(pContext);
    final vTheme = Theme.of(pContext).textTheme;
    final vLocale = Localizations.localeOf(pContext).toString();
    final vFullWindow = chartWindow(widget.readings, _span);
    final vWindow = _zoom != null && vFullWindow != null ? _zoom : vFullWindow;
    final vPoints = vWindow == null
        ? <ChartPoint>[]
        : bucketReadings(widget.readings, pFrom: vWindow.from, pTo: vWindow.to);
    final vOutdoorPoints = vWindow == null || !_showOutdoor
        ? <ChartPoint>[]
        : bucketReadings(widget.outdoor, pFrom: vWindow.from, pTo: vWindow.to);

    final vClimPoints = vWindow == null
        ? <ChartPoint>[]
        : bucketReadings(widget.clim, pFrom: vWindow.from, pTo: vWindow.to);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          children: [
            for (final vSpan in ChartSpan.values)
              ChoiceChip(
                key: Key('chart-span-${vSpan.name}'),
                label: Text(_spanLabel(vTexts, vSpan)),
                selected: _span == vSpan,
                onSelected: (_) => setState(() {
                  _span = vSpan;
                  _picked = null;
                  _zoom = null;
                }),
              ),
            if (_zoom != null)
              ActionChip(
                key: const Key('chart-zoom-reset'),
                avatar: const Icon(Icons.zoom_out_map, size: 18),
                label: Text(vTexts.chartZoomReset),
                onPressed: () => setState(() {
                  _zoom = null;
                  _picked = null;
                }),
              ),
            if (widget.outdoor.isNotEmpty)
              FilterChip(
                key: const Key('chart-outdoor'),
                label: Text(vTexts.chartOutdoor),
                selected: _showOutdoor,
                onSelected: (pValue) => setState(() => _showOutdoor = pValue),
              ),
          ],
        ),
        const SizedBox(height: 8),
        if (vWindow == null || vPoints.length < 2)
          Text(vTexts.chartDetailNone, key: const Key('readings-chart-none'))
        else
          ..._chart(
            pContext,
            vTexts,
            vUnits,
            vColors,
            vTheme,
            vLocale,
            vWindow,
            vPoints,
            vOutdoorPoints,
            vClimPoints,
          ),
      ],
    );
  }

  List<Widget> _chart(
    BuildContext pContext,
    AppLocalizations pTexts,
    Units pUnits,
    HomeColors pColors,
    TextTheme pTheme,
    String pLocale,
    ({DateTime from, DateTime to}) pWindow,
    List<ChartPoint> pPoints,
    List<ChartPoint> pOutdoor,
    List<ChartPoint> pClim,
  ) {
    final vWhen = _span == ChartSpan.day
        ? DateFormat.Hm(pLocale)
        : DateFormat.MMMd(pLocale).add_Hm();
    final vAxisDate = _span == ChartSpan.day ? DateFormat.Hm(pLocale) : DateFormat.MMMd(pLocale);
    final vHumidities = [for (final vPoint in pPoints) vPoint.humidity];
    final vScale = tempScale(
      [
        for (final vPoint in [...pPoints, ...pClim]) ...[vPoint.tempMin, vPoint.tempMax],
      ],
      [for (final vPoint in pOutdoor) vPoint.temp],
    );
    final vTempLow = vScale.low;
    final vTempHigh = vScale.high;
    final vHumidityLow = vHumidities.reduce((pA, pB) => pA < pB ? pA : pB);
    final vHumidityHigh = vHumidities.reduce((pA, pB) => pA > pB ? pA : pB);
    final vMiddle = pWindow.from.add(pWindow.to.difference(pWindow.from) ~/ 2);
    final vStats = chartStats(widget.readings, pFrom: pWindow.from, pTo: pWindow.to);
    final vPicked = _picked != null && _picked! < pPoints.length ? pPoints[_picked!] : null;

    return [
      Text(
        vPicked == null
            ? pTexts.chartTouchHint
            : pTexts.chartDayReadout(
                vWhen.format(vPicked.at),
                pUnits.temp(vPicked.temp),
                pTexts.humidityValue(vPicked.humidity.round().toString()),
              ),
        key: const Key('readings-chart-readout'),
        style: pTheme.labelMedium,
      ),
      if (pClim.isNotEmpty)
        Text(
          pTexts.chartClimNote,
          key: const Key('readings-chart-clim-note'),
          style: pTheme.labelSmall,
        ),
      Semantics(
        container: true,
        label: pTexts.chartDetailLabel(_spanLabel(pTexts, _span)),
        child: AxisFrame(
          height: 200,
          left: scaleLabels(
            pMin: vTempLow,
            pMax: vTempHigh,
            pFormat: pUnits.temp,
            pColor: pColors.temperature,
          ),
          right: scaleLabels(
            pMin: vHumidityLow,
            pMax: vHumidityHigh,
            pFormat: (pValue) => pTexts.humidityValue(pValue.round().toString()),
            pColor: pColors.humidity,
          ),
          bottom: [
            vAxisDate.format(pWindow.from),
            vAxisDate.format(vMiddle),
            vAxisDate.format(pWindow.to),
          ],
          child: LayoutBuilder(
            builder: (pContext, pBox) => Listener(
              onPointerDown: (pEvent) => _pointerDown(pEvent, pBox.maxWidth, pWindow),
              onPointerMove: (pEvent) => _pointerMove(pEvent, pBox.maxWidth),
              onPointerUp: _pointerEnd,
              onPointerCancel: _pointerEnd,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapDown: (pDetails) => _pick(
                  pDetails.localPosition.dx,
                  pBox.maxWidth,
                  pWindow.from,
                  pWindow.to,
                  pPoints,
                ),
                onHorizontalDragUpdate: (pDetails) => _pick(
                  pDetails.localPosition.dx,
                  pBox.maxWidth,
                  pWindow.from,
                  pWindow.to,
                  pPoints,
                ),
                child: CustomPaint(
                  painter: ReadingsChartPainter(
                    points: pPoints,
                    outdoor: pOutdoor,
                    clim: pClim,
                    from: pWindow.from,
                    to: pWindow.to,
                    temperature: pColors.temperature,
                    humidity: pColors.humidity,
                    grid: Theme.of(pContext).colorScheme.outlineVariant,
                    outdoorColor: Theme.of(pContext).colorScheme.onSurfaceVariant,
                    picked: _picked,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
      if (vScale.separate)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            pTexts.chartOutdoorOwnScale(
              pUnits.temp(vScale.outdoorLow),
              pUnits.temp(vScale.outdoorHigh),
            ),
            key: const Key('readings-chart-outdoor-scale'),
            style: pTheme.bodySmall?.copyWith(
              color: Theme.of(pContext).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      if (vStats != null) ...[
        const SizedBox(height: 8),
        Text(
          pTexts.chartStatsTemp(
            pUnits.temp(vStats.tempMin),
            vWhen.format(vStats.tempMinAt),
            pUnits.temp(vStats.tempMax),
            vWhen.format(vStats.tempMaxAt),
            pUnits.temp(vStats.tempMean),
          ),
          key: const Key('readings-chart-temp-stats'),
          style: pTheme.bodySmall?.copyWith(color: pColors.temperature),
        ),
        Text(
          pTexts.chartStatsHumidity(
            vStats.humidityMin.round(),
            vStats.humidityMax.round(),
            vStats.humidityMean.round(),
          ),
          key: const Key('readings-chart-humidity-stats'),
          style: pTheme.bodySmall?.copyWith(color: pColors.humidity),
        ),
      ],
    ];
  }
}

class ReadingsChartPainter extends CustomPainter {
  ReadingsChartPainter({
    required this.points,
    required this.outdoor,
    this.clim = const [],
    required this.from,
    required this.to,
    required this.temperature,
    required this.humidity,
    required this.grid,
    required this.outdoorColor,
    this.picked,
  });

  final List<ChartPoint> points;
  final List<ChartPoint> outdoor;

  /// Relevés de la clim dans les trous du capteur, en pointillés de la couleur de la température.
  final List<ChartPoint> clim;
  final DateTime from;
  final DateTime to;
  final Color temperature;
  final Color humidity;
  final Color grid;
  final Color outdoorColor;
  final int? picked;

  double _x(DateTime pAt, double pWidth) {
    final vSpan = to.difference(from).inMilliseconds;

    return vSpan <= 0 ? pWidth / 2 : pWidth * pAt.difference(from).inMilliseconds / vSpan;
  }

  /// Tronçons de points sans trou entre eux.
  static List<List<ChartPoint>> segments(List<ChartPoint> pPoints) {
    final rSegments = <List<ChartPoint>>[];
    for (final vPoint in pPoints) {
      if (rSegments.isEmpty || vPoint.gapBefore) {
        rSegments.add([vPoint]);
      } else {
        rSegments.last.add(vPoint);
      }
    }

    return rSegments;
  }

  void _dashed(Canvas pCanvas, Path pPath, Paint pPaint) {
    for (final vMetric in pPath.computeMetrics()) {
      var vAt = 0.0;
      while (vAt < vMetric.length) {
        pCanvas.drawPath(vMetric.extractPath(vAt, vAt + 6), pPaint);
        vAt += 11;
      }
    }
  }

  @override
  void paint(Canvas pCanvas, Size pSize) {
    if (points.length < 2) {
      return;
    }
    final vGrid = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (var vRow = 0; vRow <= 4; vRow++) {
      final vY = pSize.height * vRow / 4;
      pCanvas.drawLine(Offset(0, vY), Offset(pSize.width, vY), vGrid);
    }
    final vScale = tempScale(
      [
        for (final vPoint in [...points, ...clim]) ...[vPoint.tempMin, vPoint.tempMax],
      ],
      [for (final vPoint in outdoor) vPoint.temp],
    );
    final vTempLow = vScale.low;
    final vTempHigh = vScale.high;
    final vHumidities = [for (final vPoint in points) vPoint.humidity];
    final vHumidityLow = vHumidities.reduce((pA, pB) => pA < pB ? pA : pB);
    final vHumidityHigh = vHumidities.reduce((pA, pB) => pA > pB ? pA : pB);

    double scaled(double pValue, double pLow, double pHigh) =>
        pHigh == pLow ? 0.5 : (pValue - pLow) / (pHigh - pLow);
    double yTemp(double pValue) =>
        pSize.height * (1 - 0.1 - 0.8 * scaled(pValue, vTempLow, vTempHigh));
    double yOutdoor(double pValue) =>
        pSize.height * (1 - 0.1 - 0.8 * scaled(pValue, vScale.outdoorLow, vScale.outdoorHigh));
    double yHumidity(double pValue) =>
        pSize.height * (1 - 0.1 - 0.8 * scaled(pValue, vHumidityLow, vHumidityHigh));

    Path line(List<ChartPoint> pSegment, double Function(ChartPoint) pY) {
      final rPath = Path();
      for (var vAt = 0; vAt < pSegment.length; vAt++) {
        final vOffset = Offset(_x(pSegment[vAt].at, pSize.width), pY(pSegment[vAt]));
        if (vAt == 0) {
          rPath.moveTo(vOffset.dx, vOffset.dy);
        } else {
          rPath.lineTo(vOffset.dx, vOffset.dy);
        }
      }

      return rPath;
    }

    final vStroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    // Bande du minimum au maximum de chaque paquet
    for (final vSegment in segments(points)) {
      if (vSegment.length < 2) {
        continue;
      }
      final vBand = Path()
        ..moveTo(_x(vSegment.first.at, pSize.width), yTemp(vSegment.first.tempMax));
      for (final vPoint in vSegment.skip(1)) {
        vBand.lineTo(_x(vPoint.at, pSize.width), yTemp(vPoint.tempMax));
      }
      for (final vPoint in vSegment.reversed) {
        vBand.lineTo(_x(vPoint.at, pSize.width), yTemp(vPoint.tempMin));
      }
      pCanvas.drawPath(vBand..close(), Paint()..color = temperature.withValues(alpha: 0.18));
    }
    for (final vSegment in segments(points)) {
      pCanvas.drawPath(
        line(vSegment, (pPoint) => yHumidity(pPoint.humidity)),
        vStroke..color = humidity,
      );
    }
    for (final vSegment in segments(outdoor)) {
      _dashed(
        pCanvas,
        line(vSegment, (pPoint) => yOutdoor(pPoint.temp)),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = outdoorColor,
      );
    }
    for (final vSegment in segments(clim)) {
      _dashed(
        pCanvas,
        line(vSegment, (pPoint) => yTemp(pPoint.temp)),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..color = temperature.withValues(alpha: 0.7),
      );
    }
    for (final vSegment in segments(points)) {
      pCanvas.drawPath(
        line(vSegment, (pPoint) => yTemp(pPoint.temp)),
        vStroke..color = temperature,
      );
    }
    // Point isolé entre deux trous : un rond, faute de ligne
    for (final vSegment in segments(points)) {
      if (vSegment.length == 1) {
        pCanvas.drawCircle(
          Offset(_x(vSegment.first.at, pSize.width), yTemp(vSegment.first.temp)),
          3,
          Paint()..color = temperature,
        );
      }
    }
    final vPicked = picked;
    if (vPicked != null && vPicked < points.length) {
      final vX = _x(points[vPicked].at, pSize.width);
      pCanvas.drawLine(
        Offset(vX, 0),
        Offset(vX, pSize.height),
        Paint()
          ..color = grid
          ..strokeWidth = 1.5,
      );
      pCanvas.drawCircle(Offset(vX, yTemp(points[vPicked].temp)), 4, Paint()..color = temperature);
      pCanvas.drawCircle(
        Offset(vX, yHumidity(points[vPicked].humidity)),
        4,
        Paint()..color = humidity,
      );
    }
  }

  @override
  bool shouldRepaint(ReadingsChartPainter pOld) =>
      pOld.points != points ||
      pOld.outdoor != outdoor ||
      pOld.clim != clim ||
      pOld.from != from ||
      pOld.to != to ||
      pOld.picked != picked ||
      pOld.temperature != temperature ||
      pOld.humidity != humidity ||
      pOld.grid != grid;
}
