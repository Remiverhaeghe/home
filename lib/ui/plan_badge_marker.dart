import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/plan_badges.dart';

/// Pastille d'alerte posée dans le coin haut droit d'une pièce du plan : un flocon pour le gel, une
/// fenêtre pour une fenêtre ouverte. La couleur ne porte pas seule le sens : l'icône et le texte
/// lu par le lecteur d'écran le disent aussi.
Widget planBadgeMarker(
  BuildContext pContext,
  PlanBadge pBadge, {
  required String pRoom,
  required double pLeft,
  required double pTop,
  required double pWidth,
}) {
  final vTexts = AppLocalizations.of(pContext);
  final (IconData vIcon, Color vColor, String vLabel) = switch (pBadge) {
    PlanBadge.veluxRain => (
      Icons.water_drop,
      const Color(0xFFC62828),
      vTexts.planBadgeVeluxRain(pRoom),
    ),
    PlanBadge.frost => (Icons.ac_unit, const Color(0xFF1E88E5), vTexts.planBadgeFrost(pRoom)),
    PlanBadge.windowOpen => (
      Icons.sensor_window,
      const Color(0xFFE65100),
      vTexts.planBadgeWindow(pRoom),
    ),
  };
  const vSize = 18.0;

  return Positioned(
    left: pLeft + pWidth - vSize - 2,
    top: pTop + 2,
    width: vSize,
    height: vSize,
    child: Semantics(
      label: vLabel,
      child: DecoratedBox(
        key: Key('plan-badge-$pRoom'),
        decoration: BoxDecoration(
          color: Colors.white,
          shape: BoxShape.circle,
          border: Border.all(color: vColor),
        ),
        child: Icon(vIcon, size: 12, color: vColor),
      ),
    ),
  );
}
