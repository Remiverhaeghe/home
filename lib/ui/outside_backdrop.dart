import 'dart:async';

import 'package:flutter/material.dart';

import '../logic/outdoor_now.dart';
import '../logic/sky_effect.dart';
import 'dashboard_sun_card.dart' show skyAnimationEnabled;

/// Fond de la carte « Dehors » : une teinte douce selon le ciel et, par brouillard, des bandes de
/// brume qui glissent derrière le texte. Rien par ciel clair ou voilé.
class OutsideBackdrop extends StatefulWidget {
  const OutsideBackdrop({super.key, required this.effects, required this.child});

  final SkyEffects effects;
  final Widget child;

  @override
  State<OutsideBackdrop> createState() => _OutsideBackdropState();
}

class _OutsideBackdropState extends State<OutsideBackdrop> with SingleTickerProviderStateMixin {
  late final AnimationController _loop = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 24),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final vMotion =
        widget.effects.fog && skyAnimationEnabled && !MediaQuery.disableAnimationsOf(context);
    if (vMotion && !_loop.isAnimating) {
      unawaited(_loop.repeat());
    } else if (!vMotion && _loop.isAnimating) {
      _loop.stop();
    }
  }

  @override
  void didUpdateWidget(OutsideBackdrop pOld) {
    super.didUpdateWidget(pOld);
    didChangeDependencies();
  }

  @override
  void dispose() {
    _loop.dispose();
    super.dispose();
  }

  Color? _tint() => switch (widget.effects.sky) {
    SkyKind.fog => const Color(0xFFB0BEC5),
    SkyKind.drizzle || SkyKind.rain => const Color(0xFF42A5F5),
    SkyKind.snow => const Color(0xFF81D4FA),
    SkyKind.thunder => const Color(0xFFFFCA28),
    _ => null,
  };

  @override
  Widget build(BuildContext pContext) {
    final vTint = _tint();
    if (vTint == null) {
      return widget.child;
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Stack(
        children: [
          Positioned.fill(
            child: ExcludeSemantics(
              child: RepaintBoundary(
                child: CustomPaint(
                  key: const Key('dash-outside-backdrop'),
                  painter: _BackdropPainter(tint: vTint, fog: widget.effects.fog, loop: _loop),
                ),
              ),
            ),
          ),
          widget.child,
        ],
      ),
    );
  }
}

class _BackdropPainter extends CustomPainter {
  _BackdropPainter({required this.tint, required this.fog, required this.loop})
    : super(repaint: loop);

  final Color tint;
  final bool fog;
  final Animation<double> loop;

  @override
  bool shouldRepaint(_BackdropPainter pOld) => pOld.tint != tint || pOld.fog != fog;

  @override
  void paint(Canvas pCanvas, Size pSize) {
    final vRect = Offset.zero & pSize;
    pCanvas.drawRect(
      vRect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [tint.withValues(alpha: 0.18), tint.withValues(alpha: 0.02)],
        ).createShader(vRect),
    );
    if (!fog) {
      return;
    }
    final vBand = Paint()
      ..color = Colors.white.withValues(alpha: 0.16)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14);
    for (var vIndex = 0; vIndex < 4; vIndex++) {
      final vWidth = pSize.width * 0.9;
      final vSlide = (loop.value + vIndex / 4) % 1;
      final vX = -vWidth + vSlide * (pSize.width + vWidth);
      final vY = pSize.height * (0.1 + 0.24 * vIndex);
      pCanvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(vX, vY, vWidth, 34), const Radius.circular(17)),
        vBand,
      );
    }
  }
}
