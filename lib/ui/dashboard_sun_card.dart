import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/house.dart';
import '../logic/sun_arc.dart';
import '../logic/sun_times.dart';
import 'dashboard_title.dart';

/// Lever et coucher du soleil du jour, avec un schéma où le soleil avance au fil de l'heure. Les
/// heures viennent des seules coordonnées de la maison, sans réseau.
class DashboardSunCard extends StatefulWidget {
  const DashboardSunCard({super.key, required this.location, this.clock = DateTime.now});

  final HouseLocation? location;
  final DateTime Function() clock;

  @override
  State<DashboardSunCard> createState() => _DashboardSunCardState();
}

class _DashboardSunCardState extends State<DashboardSunCard> {
  Timer? _timer;
  late DateTime _now = widget.clock();

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) {
        setState(() => _now = widget.clock());
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vTheme = Theme.of(pContext);
    final vLocation = widget.location;
    final vTimes = vLocation == null
        ? null
        : sunTimes(vLocation.latitude, vLocation.longitude, _now);
    final vHour = DateFormat.Hm(Localizations.localeOf(pContext).toString());

    return Card(
      key: const Key('dash-sun'),
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            DashboardTitle(
              icon: vTimes == null || (_now.isAfter(vTimes.sunrise) && _now.isBefore(vTimes.sunset))
                  ? Icons.wb_sunny
                  : Icons.nightlight_round,
              iconKey: const Key('dash-sun-icon'),
              text: vTexts.dashSunTitle,
            ),
            const SizedBox(height: 8),
            if (vLocation == null)
              Text(vTexts.dashSunNoLocation, key: const Key('dash-sun-nolocation'))
            else if (vTimes == null)
              Text(vTexts.dashSunNone)
            else ...[
              SizedBox(
                height: 110,
                child: CustomPaint(
                  key: const Key('dash-sun-arc'),
                  size: Size.infinite,
                  painter: _SunArcPainter(
                    progress: sunProgress(vTimes, _now),
                    before: _now.isBefore(vTimes.sunrise),
                    line: vTheme.colorScheme.outline,
                    sun: vTheme.colorScheme.tertiary,
                    night: vTheme.colorScheme.secondary,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: 16,
                children: [
                  Text(
                    vTexts.dashSunrise(vHour.format(vTimes.sunrise)),
                    key: const Key('dash-rise'),
                  ),
                  Text(vTexts.dashSunset(vHour.format(vTimes.sunset)), key: const Key('dash-set')),
                ],
              ),
              Text(
                vTexts.dashDayLength(dayLength(vTimes).inHours, dayLength(vTimes).inMinutes % 60),
                style: vTheme.textTheme.bodySmall,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Demi-cercle du lever au coucher ; le soleil y avance, et reste sous la ligne la nuit.
class _SunArcPainter extends CustomPainter {
  _SunArcPainter({
    required this.progress,
    required this.before,
    required this.line,
    required this.sun,
    required this.night,
  });

  final double? progress;
  final bool before;
  final Color line;
  final Color sun;
  final Color night;

  @override
  void paint(Canvas pCanvas, Size pSize) {
    final vBase = pSize.height - 8;
    final vRadius = math.min(pSize.width / 2 - 12, vBase - 8);
    final vCenter = Offset(pSize.width / 2, vBase);
    final vArc = Rect.fromCircle(center: vCenter, radius: vRadius);
    final vLine = Paint()
      ..color = line
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    pCanvas
      ..drawLine(Offset(0, vBase), Offset(pSize.width, vBase), vLine)
      ..drawArc(vArc, math.pi, math.pi, false, vLine..color = line.withValues(alpha: 0.5));
    final vProgress = progress;
    if (vProgress != null) {
      pCanvas.drawArc(
        vArc,
        math.pi,
        math.pi * vProgress,
        false,
        Paint()
          ..color = sun
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3,
      );
    }
    // Avant le lever le soleil attend à gauche, après le coucher il est parti à droite, sous la ligne
    final vAngle = math.pi * (vProgress ?? (before ? 0 : 1));
    final vSun = Offset(
      vCenter.dx - vRadius * math.cos(vAngle),
      vCenter.dy - vRadius * math.sin(vAngle),
    );
    pCanvas.drawCircle(vSun, 9, Paint()..color = vProgress == null ? night : sun);
  }

  @override
  bool shouldRepaint(_SunArcPainter pOld) =>
      pOld.progress != progress || pOld.before != before || pOld.sun != sun || pOld.line != line;
}
