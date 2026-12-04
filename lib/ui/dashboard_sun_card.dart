import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/house.dart';
import '../logic/sun_arc.dart';
import '../logic/sun_times.dart';
import 'dashboard_title.dart';

/// Lever et coucher du soleil du jour, avec un schéma où le soleil avance au fil de l'heure dans un
/// ciel qui change : bleu le jour, chaud à l'aube et au crépuscule, étoilé la nuit. Les heures
/// viennent des seules coordonnées de la maison, sans réseau.
/// Animation du ciel (nuages le jour, étoiles qui scintillent et étoile filante la nuit). Éteinte
/// dans les tests, où une animation sans fin empêche `pumpAndSettle` de se terminer ; l'appli la
/// coupe aussi quand le téléphone demande de réduire les animations.
bool skyAnimationEnabled = true;

/// Durée d'un tour de l'animation du ciel.
const skyLoop = Duration(seconds: 40);

class DashboardSunCard extends StatefulWidget {
  const DashboardSunCard({super.key, required this.location, this.clock = DateTime.now});

  final HouseLocation? location;
  final DateTime Function() clock;

  @override
  State<DashboardSunCard> createState() => _DashboardSunCardState();
}

class _DashboardSunCardState extends State<DashboardSunCard> with SingleTickerProviderStateMixin {
  Timer? _timer;
  late DateTime _now = widget.clock();
  late final AnimationController _sky = AnimationController(vsync: this, duration: skyLoop);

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
  void didChangeDependencies() {
    super.didChangeDependencies();
    final vMotion = skyAnimationEnabled && !MediaQuery.disableAnimationsOf(context);
    if (vMotion && !_sky.isAnimating) {
      unawaited(_sky.repeat());
    } else if (!vMotion && _sky.isAnimating) {
      _sky.stop();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _sky.dispose();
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
                // Schéma décoratif : le lever, le coucher et la durée du jour sont écrits dessous
                child: ExcludeSemantics(
                  child: RepaintBoundary(
                    child: CustomPaint(
                      key: const Key('dash-sun-arc'),
                      size: Size.infinite,
                      painter: _SunArcPainter(
                        progress: sunProgress(vTimes, _now),
                        before: _now.isBefore(vTimes.sunrise),
                        sky: _sky,
                      ),
                    ),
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

/// Le ciel du schéma : bleu le jour, orangé près du lever et du coucher, bleu nuit sinon.
(Color, Color) skyColors(double? pProgress) {
  const vNight = (Color(0xFF0B1B3A), Color(0xFF2B3F66));
  const vDay = (Color(0xFF4FA3E0), Color(0xFFBFE3F7));
  const vWarm = (Color(0xFFE8825A), Color(0xFFFBD38D));
  if (pProgress == null) {
    return vNight;
  }
  final vEdge = pProgress < 0.5 ? pProgress : 1 - pProgress;
  final vWarmth = (1 - vEdge / 0.18).clamp(0.0, 1.0);

  return (Color.lerp(vDay.$1, vWarm.$1, vWarmth)!, Color.lerp(vDay.$2, vWarm.$2, vWarmth)!);
}

/// Demi-cercle du lever au coucher ; le soleil y avance dans un ciel qui suit l'heure, et la lune
/// prend sa place la nuit.
class _SunArcPainter extends CustomPainter {
  _SunArcPainter({required this.progress, required this.before, required this.sky})
    : super(repaint: sky);

  final double? progress;
  final bool before;

  /// Tour de l'animation, de 0 à 1 ; le ciel se redessine à chaque image.
  final Animation<double> sky;

  @override
  bool shouldRepaint(_SunArcPainter pOld) =>
      pOld.progress != progress || pOld.before != before || pOld.sky != sky;

  /// Nuages : départ sur le tour, hauteur (part du ciel), taille et tours par boucle.
  static const _clouds = [
    (start: 0.0, y: 0.2, size: 1.0, turns: 1),
    (start: 0.45, y: 0.36, size: 0.7, turns: 1),
    (start: 0.75, y: 0.1, size: 0.85, turns: 2),
  ];

  /// Étoiles filantes : moment du tour où elles passent, et trajet en parts du ciel.
  static const _shooting = [
    (at: 0.1, from: Offset(0.1, 0.05), to: Offset(0.45, 0.5)),
    (at: 0.45, from: Offset(0.95, 0.08), to: Offset(0.6, 0.55)),
    (at: 0.8, from: Offset(0.4, 0.04), to: Offset(0.75, 0.46)),
  ];

  /// Part du tour pendant laquelle une étoile filante est visible.
  static const _shootingSpan = 0.035;

  /// Étoiles de la nuit, en parts de la largeur et de la hauteur du ciel.
  static const _stars = [
    Offset(0.08, 0.18),
    Offset(0.22, 0.42),
    Offset(0.37, 0.12),
    Offset(0.55, 0.3),
    Offset(0.7, 0.14),
    Offset(0.84, 0.38),
    Offset(0.93, 0.16),
  ];

  @override
  void paint(Canvas pCanvas, Size pSize) {
    final vSky = skyColors(progress);
    final vRect = Offset.zero & pSize;
    final vShape = RRect.fromRectAndRadius(vRect, const Radius.circular(12));
    pCanvas
      ..save()
      ..clipRRect(vShape)
      ..drawRect(
        vRect,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [vSky.$1, vSky.$2],
          ).createShader(vRect),
      );
    final vNight = progress == null;
    final vPhase = sky.value;
    if (vNight) {
      for (var vIndex = 0; vIndex < _stars.length; vIndex++) {
        final vAt = _stars[vIndex];
        // Huit scintillements par tour, décalés d'une étoile à l'autre
        final vAlpha = 0.65 + 0.3 * math.sin(2 * math.pi * (vPhase * 8 + vIndex * 0.37));
        pCanvas.drawCircle(
          Offset(vAt.dx * pSize.width, vAt.dy * pSize.height),
          1.3,
          Paint()..color = Colors.white.withValues(alpha: vAlpha),
        );
      }
      _shootingStar(pCanvas, pSize, vPhase);
    } else {
      _cloudLayer(pCanvas, pSize, vPhase);
    }
    final vBase = pSize.height - 14;
    final vRadius = math.min(pSize.width / 2 - 24, vBase - 22);
    final vCenter = Offset(pSize.width / 2, vBase);
    final vArc = Rect.fromCircle(center: vCenter, radius: vRadius);
    final vTrack = Path()..addArc(vArc, math.pi, math.pi);
    final vGuide = Paint()
      ..color = Colors.white.withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    for (final vMetric in vTrack.computeMetrics()) {
      for (var vAt = 0.0; vAt < vMetric.length; vAt += 12) {
        pCanvas.drawPath(vMetric.extractPath(vAt, math.min(vAt + 6, vMetric.length)), vGuide);
      }
    }
    final vProgress = progress;
    if (vProgress != null) {
      pCanvas.drawArc(
        vArc,
        math.pi,
        math.pi * vProgress,
        false,
        Paint()
          ..color = const Color(0xFFFFC83D)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round,
      );
    }
    // Le sol : une bande sombre sous l'horizon, qui cache le soleil et la lune hors du jour
    final vAngle = math.pi * (vProgress ?? (before ? 0 : 1));
    final vBody = Offset(
      vCenter.dx - vRadius * math.cos(vAngle),
      vCenter.dy - vRadius * math.sin(vAngle),
    );
    if (vNight) {
      _moon(pCanvas, Offset(pSize.width * (before ? 0.78 : 0.22), pSize.height * 0.34), vSky.$1);
    } else {
      _sun(pCanvas, vBody);
    }
    pCanvas
      ..drawRect(
        Rect.fromLTWH(0, vBase, pSize.width, pSize.height - vBase),
        Paint()..color = vNight ? const Color(0xFF0A1220) : const Color(0xFF3E5C3A),
      )
      ..restore();
  }

  /// Une traînée claire qui file en diagonale, à quelques moments du tour.
  void _shootingStar(Canvas pCanvas, Size pSize, double pPhase) {
    for (final vStar in _shooting) {
      final vT = (pPhase - vStar.at) / _shootingSpan;
      if (vT < 0 || vT > 1) {
        continue;
      }
      final vFrom = Offset(vStar.from.dx * pSize.width, vStar.from.dy * pSize.height);
      final vTo = Offset(vStar.to.dx * pSize.width, vStar.to.dy * pSize.height);
      final vHead = Offset.lerp(vFrom, vTo, vT)!;
      final vTail = Offset.lerp(vFrom, vTo, math.max(0, vT - 0.25))!;
      final vFade = math.sin(math.pi * vT);
      pCanvas
        ..drawLine(
          vTail,
          vHead,
          Paint()
            ..shader = LinearGradient(
              colors: [
                Colors.white.withValues(alpha: 0),
                Colors.white.withValues(alpha: 0.9 * vFade),
              ],
            ).createShader(Rect.fromPoints(vTail, vHead))
            ..strokeWidth = 1.8
            ..strokeCap = StrokeCap.round,
        )
        ..drawCircle(vHead, 1.8, Paint()..color = Colors.white.withValues(alpha: vFade));
    }
  }

  /// Quelques nuages qui dérivent de gauche à droite et reviennent par la gauche.
  void _cloudLayer(Canvas pCanvas, Size pSize, double pPhase) {
    final vPaint = Paint()..color = Colors.white.withValues(alpha: 0.8);
    for (final vCloud in _clouds) {
      final vWidth = 64 * vCloud.size;
      final vSlide = (vCloud.start + pPhase * vCloud.turns) % 1;
      final vX = -vWidth + vSlide * (pSize.width + 2 * vWidth);
      final vY = vCloud.y * pSize.height;
      final vUnit = 10 * vCloud.size;
      pCanvas
        ..drawCircle(Offset(vX + vWidth * 0.3, vY), vUnit * 1.1, vPaint)
        ..drawCircle(Offset(vX + vWidth * 0.5, vY - vUnit * 0.6), vUnit * 1.5, vPaint)
        ..drawCircle(Offset(vX + vWidth * 0.72, vY), vUnit * 1.2, vPaint)
        ..drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTRB(vX + vWidth * 0.3, vY, vX + vWidth * 0.72, vY + vUnit * 1.1),
            Radius.circular(vUnit * 0.55),
          ),
          vPaint,
        );
    }
  }

  void _sun(Canvas pCanvas, Offset pAt) {
    pCanvas
      ..drawCircle(
        pAt,
        26,
        Paint()
          ..shader = RadialGradient(
            colors: [
              const Color(0xFFFFC83D).withValues(alpha: 0.55),
              const Color(0xFFFFC83D).withValues(alpha: 0),
            ],
          ).createShader(Rect.fromCircle(center: pAt, radius: 26)),
      )
      ..drawCircle(pAt, 10, Paint()..color = const Color(0xFFFFD54F));
    final vRay = Paint()
      ..color = const Color(0xFFFFE082)
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    // Les rayons tournent d'un tour par boucle
    final vTurn = sky.value * 2 * math.pi;
    for (var vIndex = 0; vIndex < 8; vIndex++) {
      final vDir = Offset(
        math.cos(vIndex * math.pi / 4 + vTurn),
        math.sin(vIndex * math.pi / 4 + vTurn),
      );
      pCanvas.drawLine(pAt + vDir * 14, pAt + vDir * 19, vRay);
    }
  }

  void _moon(Canvas pCanvas, Offset pAt, Color pSky) {
    pCanvas
      ..drawCircle(pAt, 11, Paint()..color = const Color(0xFFF1F4FA))
      ..drawCircle(pAt + const Offset(5, -3), 10, Paint()..color = pSky);
  }

  @override
  bool shouldRepaint(_SunArcPainter pOld) => pOld.progress != progress || pOld.before != before;
}
