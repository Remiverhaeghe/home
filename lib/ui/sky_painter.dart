import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../logic/moon_phase.dart';
import '../logic/outdoor_now.dart';
import '../logic/sky_effect.dart';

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

/// Couleurs du ciel avec la météo : gris quand le ciel est couvert (plus sombre en orage), pâle et
/// bleuté par temps de gel.
(Color, Color) weatherSkyColors(double? pProgress, SkyEffects pEffects, {double pTwilight = 0}) {
  var vColors = skyColors(pProgress);
  if (pProgress == null && pTwilight > 0) {
    // Aube et crépuscule : la nuit se teinte de violet en haut et d'orange à l'horizon
    vColors = (
      Color.lerp(vColors.$1, const Color(0xFF4A3470), pTwilight * 0.7)!,
      Color.lerp(vColors.$2, const Color(0xFFE8825A), pTwilight * 0.9)!,
    );
  }
  if (pEffects.overcast) {
    final vGrey = pEffects.thunder
        ? (const Color(0xFF3F4852), const Color(0xFF6B7683))
        : pProgress == null
        ? (const Color(0xFF151C2B), const Color(0xFF3A4456))
        : (const Color(0xFF7F8B97), const Color(0xFFC3CBD3));
    final vAmount = pEffects.sky == SkyKind.cloudy ? 0.6 : 0.85;
    vColors = (
      Color.lerp(vColors.$1, vGrey.$1, vAmount)!,
      Color.lerp(vColors.$2, vGrey.$2, vAmount)!,
    );
  }
  if (pEffects.frost) {
    const vIce = Color(0xFFD6EBFF);
    vColors = (Color.lerp(vColors.$1, vIce, 0.12)!, Color.lerp(vColors.$2, vIce, 0.25)!);
  }

  return vColors;
}

/// Nombre entre 0 et 1 qui ne dépend que de [pIndex] et [pSalt] : les mêmes gouttes, flocons et
/// étoiles se retrouvent à chaque image, sans tirage au sort.
double _hash(int pIndex, int pSalt) {
  final vValue = math.sin(pIndex * 12.9898 + pSalt * 78.233) * 43758.5453;

  return vValue - vValue.floorToDouble();
}

/// Ciel du tableau de bord : le soleil ou la lune (avec sa phase) sans arc, des nuages, et par-dessus
/// la météo du moment : pluie, neige, brouillard, orage, gel et vent. Tout est redessiné à chaque
/// image de [sky] ; à l'arrêt, une seule image fixe.
class SkyPainter extends CustomPainter {
  SkyPainter({
    required this.progress,
    required this.before,
    required this.sky,
    required this.effects,
    required this.moon,
    this.twilight = 0,
  }) : super(repaint: sky);

  /// Avancement du soleil du lever (0) au coucher (1) ; null la nuit.
  final double? progress;
  final bool before;

  /// Tour de l'animation, de 0 à 1.
  final Animation<double> sky;
  final SkyEffects effects;
  final MoonPhase moon;

  /// De 0 à 1 dans la demi-heure qui précède le lever et suit le coucher ; 0 en plein jour et en pleine nuit.
  final double twilight;

  @override
  bool shouldRepaint(SkyPainter pOld) =>
      pOld.twilight != twilight ||
      pOld.progress != progress ||
      pOld.before != before ||
      pOld.sky != sky ||
      pOld.effects != effects ||
      pOld.moon.name != moon.name ||
      pOld.moon.fraction != moon.fraction;

  /// Nuages : départ sur le tour, hauteur (part du ciel), taille et tours par boucle.
  static const _clouds = [
    (start: 0.0, y: 0.2, size: 1.0, turns: 1),
    (start: 0.45, y: 0.36, size: 0.7, turns: 1),
    (start: 0.75, y: 0.1, size: 0.85, turns: 2),
    (start: 0.2, y: 0.28, size: 0.9, turns: 2),
    (start: 0.6, y: 0.18, size: 1.1, turns: 1),
    (start: 0.9, y: 0.4, size: 0.8, turns: 1),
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
    final vColors = weatherSkyColors(progress, effects, pTwilight: twilight);
    final vRect = Offset.zero & pSize;
    final vNight = progress == null;
    final vPhase = sky.value;
    pCanvas
      ..save()
      ..clipRRect(RRect.fromRectAndRadius(vRect, const Radius.circular(12)))
      ..drawRect(
        vRect,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [vColors.$1, vColors.$2],
          ).createShader(vRect),
      );
    if (vNight) {
      _starField(pCanvas, pSize, vPhase);
    }
    _horizonGlow(pCanvas, pSize);
    // Le soleil et la lune passent derrière les nuages : voilés quand le ciel est couvert
    pCanvas.saveLayer(
      vRect,
      Paint()
        ..color = Colors.white.withValues(alpha: effects.light * (vNight ? 1 - 0.5 * twilight : 1)),
    );
    if (vNight) {
      _moon(pCanvas, Offset(pSize.width * (before ? 0.78 : 0.22), pSize.height * 0.34), vColors.$1);
    } else {
      final vEdge = progress! < 0.5 ? progress! : 1 - progress!;
      _sun(pCanvas, _sunAt(pSize, progress!), (1 - vEdge / 0.18).clamp(0.0, 1.0));
    }
    pCanvas.restore();
    _cloudLayer(pCanvas, pSize, vPhase, vNight);
    if (effects.fog) {
      _fog(pCanvas, pSize, vPhase);
    }
    if (effects.rain) {
      _rain(pCanvas, pSize, vPhase);
    }
    if (effects.snow) {
      _snow(pCanvas, pSize, vPhase);
    }
    if (effects.wind) {
      _windStreaks(pCanvas, pSize, vPhase);
    }
    if (effects.frost) {
      _frost(pCanvas, pSize, vPhase);
    }
    if (effects.thunder) {
      _lightning(pCanvas, pSize, vPhase);
    }
    // Le sol : une bande sous l'horizon, qui cache le soleil près du lever et du coucher
    final vBase = pSize.height - 14;
    pCanvas
      ..drawRect(
        Rect.fromLTWH(0, vBase, pSize.width, pSize.height - vBase),
        Paint()
          ..color = effects.snow || (effects.frost && !vNight)
              ? const Color(0xFFE8EEF4)
              : vNight
              ? const Color(0xFF0A1220)
              : const Color(0xFF3E5C3A),
      )
      ..restore();
  }

  /// Lueur orangée à l'horizon, du côté où le soleil se lève ou se couche : près du lever et du
  /// coucher, et dans la demi-heure d'aube et de crépuscule.
  void _horizonGlow(Canvas pCanvas, Size pSize) {
    final vProgress = progress;
    final vEdge = vProgress == null ? 1.0 : (vProgress < 0.5 ? vProgress : 1 - vProgress);
    final vStrength = math
        .max(vProgress == null ? 0.0 : 1 - vEdge / 0.18, twilight)
        .clamp(0.0, 1.0);
    if (vStrength <= 0) {
      return;
    }
    final vRising = vProgress == null ? before : vProgress < 0.5;
    final vCenter = Offset(pSize.width * (vRising ? 0.14 : 0.86), pSize.height - 14);
    final vRadius = pSize.width * 0.6;
    pCanvas.drawCircle(
      vCenter,
      vRadius,
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFFFF8A50).withValues(alpha: 0.55 * vStrength * effects.light),
            const Color(0xFFFF8A50).withValues(alpha: 0),
          ],
        ).createShader(Rect.fromCircle(center: vCenter, radius: vRadius)),
    );
  }

  /// Le soleil monte du lever au zénith puis descend, sans trait : un chemin en arc, invisible.
  Offset _sunAt(Size pSize, double pProgress) => Offset(
    pSize.width * (0.14 + 0.72 * pProgress),
    pSize.height * (0.78 - 0.56 * math.sin(math.pi * pProgress)),
  );

  void _starField(Canvas pCanvas, Size pSize, double pPhase) {
    final vVisible = (effects.light < 0.5 ? 0.0 : effects.light) * (1 - twilight);
    if (vVisible > 0) {
      for (var vIndex = 0; vIndex < _stars.length; vIndex++) {
        final vAt = _stars[vIndex];
        // Huit scintillements par tour, décalés d'une étoile à l'autre
        final vAlpha =
            (0.65 + 0.3 * math.sin(2 * math.pi * (pPhase * 8 + vIndex * 0.37))) * vVisible;
        pCanvas.drawCircle(
          Offset(vAt.dx * pSize.width, vAt.dy * pSize.height),
          1.3,
          Paint()..color = Colors.white.withValues(alpha: vAlpha),
        );
      }
    }
    if (!effects.overcast) {
      _shootingStar(pCanvas, pSize, pPhase);
    }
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

  /// Nuages qui dérivent de gauche à droite et reviennent par la gauche : un seul par ciel dégagé,
  /// trois par ciel voilé, six par ciel couvert, plus gris et plus sombres sous la pluie.
  void _cloudLayer(Canvas pCanvas, Size pSize, double pPhase, bool pNight) {
    final vCount = switch (effects.sky) {
      SkyKind.clear => pNight ? 0 : 1,
      SkyKind.partly => 3,
      _ => 6,
    };
    final vTone = pNight
        ? const Color(0xFF3A4660)
        : effects.thunder
        ? const Color(0xFF69727D)
        : effects.rain || effects.snow
        ? const Color(0xFFB4BCC5)
        : effects.sky == SkyKind.cloudy || effects.fog
        ? const Color(0xFFDDE2E7)
        : Colors.white;
    final vPaint = Paint()
      ..color = vTone.withValues(alpha: effects.sky == SkyKind.clear ? 0.6 : 0.88);
    // Le vent pousse les nuages : deux tours de plus par boucle
    final vExtra = effects.wind ? 2 : 0;
    for (var vIndex = 0; vIndex < vCount; vIndex++) {
      final vCloud = _clouds[vIndex];
      final vWidth = 64 * vCloud.size;
      final vSlide = (vCloud.start + pPhase * (vCloud.turns + vExtra)) % 1;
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

  /// Bandes de brume qui glissent lentement.
  void _fog(Canvas pCanvas, Size pSize, double pPhase) {
    final vPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.28)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7);
    for (var vIndex = 0; vIndex < 3; vIndex++) {
      final vWidth = pSize.width * 0.8;
      final vSlide = (pPhase + vIndex / 3) % 1;
      final vX = -vWidth + vSlide * (pSize.width + vWidth);
      final vY = pSize.height * (0.3 + 0.2 * vIndex);
      pCanvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(vX, vY, vWidth, 16), const Radius.circular(8)),
        vPaint,
      );
    }
  }

  /// Gouttes en diagonale : plus nombreuses quand la pluie est forte, couchées par le vent.
  void _rain(Canvas pCanvas, Size pSize, double pPhase) {
    final vPaint = Paint()
      ..color = const Color(0xFFDDEBFF).withValues(alpha: 0.6)
      ..strokeWidth = 1.2
      ..strokeCap = StrokeCap.round;
    final vCount = (16 + 34 * effects.intensity).round();
    final vSlant = effects.wind ? 7.0 : 3.0;
    final vFall = pSize.height - 14 + 20;
    for (var vIndex = 0; vIndex < vCount; vIndex++) {
      // Un nombre entier de chutes par tour : la boucle se referme sans saut
      final vCycles = 18 + (_hash(vIndex, 2) * 8).floor();
      final vY = ((pPhase * vCycles + _hash(vIndex, 3)) % 1) * vFall - 10;
      final vX = _hash(vIndex, 1) * pSize.width;
      pCanvas.drawLine(Offset(vX, vY), Offset(vX - vSlant, vY + 6 + 5 * _hash(vIndex, 4)), vPaint);
    }
  }

  /// Flocons qui tombent lentement en se balançant.
  void _snow(Canvas pCanvas, Size pSize, double pPhase) {
    final vPaint = Paint()..color = Colors.white.withValues(alpha: 0.92);
    final vCount = (12 + 28 * effects.intensity).round();
    final vFall = pSize.height - 14 + 10;
    for (var vIndex = 0; vIndex < vCount; vIndex++) {
      final vCycles = 3 + (_hash(vIndex, 2) * 3).floor();
      final vY = ((pPhase * vCycles + _hash(vIndex, 3)) % 1) * vFall - 5;
      final vSway = math.sin(2 * math.pi * (pPhase * (2 + vIndex % 3) + _hash(vIndex, 5))) * 6;
      final vDrift = effects.wind ? (vY / vFall) * 14 : 0.0;
      pCanvas.drawCircle(
        Offset(_hash(vIndex, 1) * pSize.width + vSway + vDrift, vY),
        1.1 + 1.6 * _hash(vIndex, 4),
        vPaint,
      );
    }
  }

  /// Traits de vent qui traversent le ciel de gauche à droite.
  void _windStreaks(Canvas pCanvas, Size pSize, double pPhase) {
    final vPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.45)
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round;
    for (var vIndex = 0; vIndex < 6; vIndex++) {
      final vCycles = 5 + vIndex % 3;
      final vX = ((pPhase * vCycles + _hash(vIndex, 7)) % 1) * (pSize.width + 60) - 30;
      final vY = pSize.height * (0.12 + 0.55 * _hash(vIndex, 8));
      pCanvas.drawLine(Offset(vX, vY), Offset(vX + 18 + 10 * _hash(vIndex, 9), vY), vPaint);
    }
  }

  /// Petits cristaux de givre qui scintillent.
  void _frost(Canvas pCanvas, Size pSize, double pPhase) {
    for (var vIndex = 0; vIndex < 12; vIndex++) {
      final vTwinkle = math.pow(
        0.5 + 0.5 * math.sin(2 * math.pi * (pPhase * (4 + vIndex % 3) + _hash(vIndex, 11))),
        3,
      );
      final vAt = Offset(_hash(vIndex, 12) * pSize.width, _hash(vIndex, 13) * (pSize.height - 24));
      final vPaint = Paint()
        ..color = const Color(0xFFEAF6FF).withValues(alpha: 0.25 + 0.7 * vTwinkle)
        ..strokeWidth = 1;
      final vArm = 2.0 + 2.5 * vTwinkle;
      pCanvas
        ..drawLine(vAt - Offset(vArm, 0), vAt + Offset(vArm, 0), vPaint)
        ..drawLine(vAt - Offset(0, vArm), vAt + Offset(0, vArm), vPaint);
    }
  }

  /// Deux éclairs par tour : le ciel blanchit un instant et un éclair en zigzag apparaît.
  void _lightning(Canvas pCanvas, Size pSize, double pPhase) {
    const vSpan = 0.02;
    for (final vAt in const [0.12, 0.57]) {
      final vT = (pPhase - vAt) / vSpan;
      if (vT < 0 || vT > 1) {
        continue;
      }
      final vFade = math.sin(math.pi * vT);
      final vX = pSize.width * (vAt < 0.5 ? 0.62 : 0.3);
      final vHeight = pSize.height - 14;
      pCanvas
        ..drawRect(
          Offset.zero & pSize,
          Paint()..color = Colors.white.withValues(alpha: 0.45 * vFade),
        )
        ..drawPath(
          Path()
            ..moveTo(vX, 0)
            ..lineTo(vX - 7, vHeight * 0.4)
            ..lineTo(vX + 2, vHeight * 0.4)
            ..lineTo(vX - 6, vHeight),
          Paint()
            ..color = const Color(0xFFFFF59D).withValues(alpha: vFade)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.2
            ..strokeJoin = StrokeJoin.round,
        );
    }
  }

  /// [pWarm] va de 0 (en plein jour) à 1 (au ras de l'horizon) : le soleil rougit et grossit.
  void _sun(Canvas pCanvas, Offset pAt, double pWarm) {
    final vGlow = Color.lerp(const Color(0xFFFFC83D), const Color(0xFFFF7043), pWarm)!;
    final vScale = 1 + 0.35 * pWarm;
    pCanvas
      ..drawCircle(
        pAt,
        26 * vScale,
        Paint()
          ..shader = RadialGradient(
            colors: [vGlow.withValues(alpha: 0.55), vGlow.withValues(alpha: 0)],
          ).createShader(Rect.fromCircle(center: pAt, radius: 26 * vScale)),
      )
      ..drawCircle(
        pAt,
        10 * vScale,
        Paint()..color = Color.lerp(const Color(0xFFFFD54F), const Color(0xFFFF8A50), pWarm)!,
      );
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

  /// La lune avec sa vraie phase : la part éclairée est à droite quand elle grandit, à gauche quand
  /// elle décroît (vue de l'hémisphère nord). Le reste du disque reste visible, très sombre.
  void _moon(Canvas pCanvas, Offset pAt, Color pSky) {
    const vRadius = 11.0;
    final vFlat = math.cos(2 * math.pi * moon.cycle);
    pCanvas
      ..drawCircle(
        pAt,
        26,
        Paint()
          ..shader = RadialGradient(
            colors: [
              const Color(0xFFF1F4FA).withValues(alpha: 0.18 * moon.fraction),
              const Color(0xFFF1F4FA).withValues(alpha: 0),
            ],
          ).createShader(Rect.fromCircle(center: pAt, radius: 26)),
      )
      ..drawCircle(pAt, vRadius, Paint()..color = Color.lerp(pSky, const Color(0xFF8A95AD), 0.45)!)
      ..save()
      ..translate(pAt.dx, pAt.dy);
    if (!moon.waxing) {
      pCanvas.scale(-1, 1);
    }
    // Moitié droite du disque, puis retour par la limite jour-nuit : une demi-ellipse qui bombe
    // vers la droite pour un croissant, vers la gauche pour une lune gibbeuse
    final vLit = Path()
      ..moveTo(0, -vRadius)
      ..arcToPoint(const Offset(0, vRadius), radius: const Radius.circular(vRadius))
      ..arcToPoint(
        const Offset(0, -vRadius),
        radius: Radius.elliptical(math.max(0.01, vRadius * vFlat.abs()), vRadius),
        clockwise: vFlat < 0,
      )
      ..close();
    pCanvas
      ..drawPath(vLit, Paint()..color = const Color(0xFFF1F4FA))
      ..restore();
  }
}
