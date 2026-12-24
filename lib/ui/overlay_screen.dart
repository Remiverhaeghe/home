import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/overlay_series.dart';
import '../logic/reading.dart';
import '../state/sensors_controller.dart';
import 'axis_frame.dart';
import 'units_scope.dart';

/// Couleurs des courbes superposées, assez éloignées pour se distinguer sur fond sombre comme clair.
const overlayColors = <Color>[
  Color(0xFFE59A2F),
  Color(0xFF3B8FD9),
  Color(0xFF4CAF7A),
  Color(0xFFD9534F),
  Color(0xFF9B6BD1),
  Color(0xFF2FB5B5),
];

/// Jusqu'à six capteurs sur les mêmes courbes, température et humidité en moyenne par jour : voir
/// d'un coup quelle pièce chauffe, laquelle reste humide.
class OverlayScreen extends StatefulWidget {
  const OverlayScreen({super.key, required this.controller});

  final SensorsController controller;

  @override
  State<OverlayScreen> createState() => _OverlayScreenState();
}

class _OverlayScreenState extends State<OverlayScreen> {
  final _picked = <String>[];

  @override
  void initState() {
    super.initState();
    _picked.addAll(widget.controller.sensors.take(3).map((pSensor) => pSensor.name));
  }

  void _toggle(String pName) {
    setState(() {
      if (_picked.contains(pName)) {
        _picked.remove(pName);
      } else if (_picked.length < overlayMaxSensors) {
        _picked.add(pName);
      }
    });
  }

  Widget _chart(
    BuildContext pContext, {
    required String pTitle,
    required OverlayData pData,
    required List<List<double?>> pValues,
    required String Function(double) pFormat,
    required List<String> pDates,
    required String pLabel,
  }) {
    final vRange = overlayRange(pValues);
    final vScheme = Theme.of(pContext).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(pTitle, style: Theme.of(pContext).textTheme.titleMedium),
        const SizedBox(height: 8),
        if (vRange == null)
          const SizedBox.shrink()
        else
          Semantics(
            container: true,
            label: pLabel,
            child: AxisFrame(
              height: 180,
              left: scaleLabels(pMin: vRange.low, pMax: vRange.high, pFormat: pFormat),
              bottom: pDates,
              child: CustomPaint(
                painter: OverlayPainter(
                  values: pValues,
                  colors: overlayColors,
                  grid: vScheme.outlineVariant,
                ),
                size: Size.infinite,
              ),
            ),
          ),
        const SizedBox(height: 16),
      ],
    );
  }

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vSensors = widget.controller.sensors;
    final vNames = [for (final vSensor in vSensors) vSensor.name];
    final vOrdered = [
      for (final vName in vNames)
        if (_picked.contains(vName)) vName,
    ];
    final vData = overlayDays({
      for (final vSensor in vSensors)
        if (vOrdered.contains(vSensor.name)) vSensor.name: vSensor.readings,
    });
    final vDay = DateFormat.MMMd(Localizations.localeOf(pContext).toString());
    final vDates = [
      if (vData.days.isNotEmpty) vDay.format(vData.days.first),
      if (vData.days.length > 1) vDay.format(vData.days.last),
    ];
    Color colorOf(String pName) => overlayColors[vOrdered.indexOf(pName) % overlayColors.length];
    Sensor? sensorOf(String pName) => vSensors.where((pS) => pS.name == pName).firstOrNull;

    return Scaffold(
      appBar: AppBar(title: Text(vTexts.overlayTitle)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final vSensor in vSensors)
                FilterChip(
                  key: Key('overlay-${vSensor.name}'),
                  avatar: vOrdered.contains(vSensor.name)
                      ? Icon(Icons.circle, size: 14, color: colorOf(vSensor.name))
                      : null,
                  label: Text(vSensor.title),
                  selected: vOrdered.contains(vSensor.name),
                  onSelected: (_) => _toggle(vSensor.name),
                ),
            ],
          ),
          const SizedBox(height: 16),
          if (!vData.drawable || vOrdered.length < 2)
            Text(vTexts.overlayNotEnough)
          else ...[
            _chart(
              pContext,
              pTitle: vTexts.compareTemperature,
              pData: vData,
              pValues: [for (final vSeries in vData.series) vSeries.temps],
              pFormat: UnitsScope.of(pContext).temp,
              pDates: vDates,
              pLabel: vTexts.overlayChartLabel(vOrdered.length, vData.days.length),
            ),
            _chart(
              pContext,
              pTitle: vTexts.compareHumidity,
              pData: vData,
              pValues: [for (final vSeries in vData.series) vSeries.humidities],
              pFormat: (pValue) => vTexts.humidityValue(pValue.round().toString()),
              pDates: vDates,
              pLabel: vTexts.overlayChartLabel(vOrdered.length, vData.days.length),
            ),
            Wrap(
              spacing: 12,
              runSpacing: 4,
              children: [
                for (final vName in vOrdered)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.circle, size: 12, color: colorOf(vName)),
                      const SizedBox(width: 4),
                      Text(sensorOf(vName)?.title ?? vName),
                    ],
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Des courbes sur une même échelle ; un jour sans relevé laisse un trou dans la courbe.
class OverlayPainter extends CustomPainter {
  OverlayPainter({required this.values, required this.colors, required this.grid});

  final List<List<double?>> values;
  final List<Color> colors;
  final Color grid;

  @override
  void paint(Canvas pCanvas, Size pSize) {
    final vRange = overlayRange(values);
    if (vRange == null) {
      return;
    }
    final vGrid = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (var vRow = 0; vRow <= 4; vRow++) {
      final vY = pSize.height * vRow / 4;
      pCanvas.drawLine(Offset(0, vY), Offset(pSize.width, vY), vGrid);
    }
    for (final (vAt, vList) in values.indexed) {
      final vPaint = Paint()
        ..color = colors[vAt % colors.length]
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round;
      final vPath = Path();
      var vOpen = false;
      for (var vDay = 0; vDay < vList.length; vDay++) {
        final vValue = vList[vDay];
        if (vValue == null) {
          vOpen = false;
          continue;
        }
        final vX = vList.length == 1 ? pSize.width / 2 : pSize.width * vDay / (vList.length - 1);
        final vShare = vRange.high == vRange.low
            ? 0.5
            : (vValue - vRange.low) / (vRange.high - vRange.low);
        final vY = pSize.height * (1 - 0.1 - 0.8 * vShare);
        if (vOpen) {
          vPath.lineTo(vX, vY);
        } else {
          vPath.moveTo(vX, vY);
          vOpen = true;
        }
      }
      pCanvas.drawPath(vPath, vPaint);
    }
  }

  @override
  bool shouldRepaint(OverlayPainter pOld) => pOld.values != values || pOld.colors != colors;
}
