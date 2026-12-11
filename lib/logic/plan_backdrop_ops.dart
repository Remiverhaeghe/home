/// Pose et calage de l'image de fond du plan (voir `plan_backdrop.dart`).
library;

import 'house_plan.dart';
import 'plan_backdrop.dart';

/// Largeurs acceptées pour l'image sur le plan : de cinquante centimètres à cent mètres.
const backdropMinWidth = 500;
const backdropMaxWidth = 100000;

bool validBackdropWidth(int pWidth) => pWidth >= backdropMinWidth && pWidth <= backdropMaxWidth;

/// Rectangle des pièces de l'étage, ou null s'il n'y en a pas.
({int left, int top, int width})? _extent(HousePlan pPlan, int pFloor) {
  final vRooms = pPlan.roomsOn(pFloor);
  if (vRooms.isEmpty) {
    return null;
  }
  final vLeft = vRooms.map((pRoom) => pRoom.left).reduce((pA, pB) => pA < pB ? pA : pB);
  final vTop = vRooms.map((pRoom) => pRoom.top).reduce((pA, pB) => pA < pB ? pA : pB);
  final vRight = vRooms.map((pRoom) => pRoom.right).reduce((pA, pB) => pA > pB ? pA : pB);

  return (left: vLeft, top: vTop, width: vRight - vLeft);
}

/// Pose l'image sur l'étage, calée sur le coin haut gauche des pièces et sur leur largeur, à moitié
/// transparente ; sans pièce, elle prend dix mètres de large depuis l'origine.
HousePlan setBackdropIn(HousePlan pPlan, {required int floor, required double aspect}) {
  if (aspect < backdropMinAspect || aspect > backdropMaxAspect) {
    return pPlan;
  }
  final vExtent = _extent(pPlan, floor);
  final vWidth = vExtent == null || !validBackdropWidth(vExtent.width) ? 10000 : vExtent.width;

  return pPlan.copyWith(
    backdrop: PlanBackdrop(
      floor: floor,
      x: vExtent?.left ?? 0,
      y: vExtent?.top ?? 0,
      width: vWidth,
      aspect: aspect,
    ),
  );
}

/// Déplace l'image de [pDx], [pDy] millimètres, ramenée à la grille.
HousePlan moveBackdropIn(HousePlan pPlan, int pDx, int pDy) {
  final vBackdrop = pPlan.backdrop;
  if (vBackdrop == null) {
    return pPlan;
  }

  return pPlan.copyWith(
    backdrop: vBackdrop.copyWith(
      x: snapToGrid(vBackdrop.x + pDx),
      y: snapToGrid(vBackdrop.y + pDy),
    ),
  );
}

/// Nouvelle largeur de l'image sur le plan, le coin haut gauche restant en place.
(HousePlan, PlanProblem?) resizeBackdropIn(HousePlan pPlan, int pWidth) {
  final vBackdrop = pPlan.backdrop;
  if (vBackdrop == null) {
    return (pPlan, PlanProblem.unknownRoom);
  }
  if (!validBackdropWidth(pWidth)) {
    return (pPlan, PlanProblem.badSize);
  }

  return (pPlan.copyWith(backdrop: vBackdrop.copyWith(width: pWidth)), null);
}

HousePlan opacityBackdropIn(HousePlan pPlan, double pOpacity) {
  final vBackdrop = pPlan.backdrop;

  return vBackdrop == null
      ? pPlan
      : pPlan.copyWith(
          backdrop: vBackdrop.copyWith(
            opacity: pOpacity.clamp(backdropMinOpacity, backdropMaxOpacity).toDouble(),
          ),
        );
}

/// Recale l'image sur le coin haut gauche et la largeur des pièces de son étage.
HousePlan fitBackdropIn(HousePlan pPlan) {
  final vBackdrop = pPlan.backdrop;
  final vExtent = vBackdrop == null ? null : _extent(pPlan, vBackdrop.floor);
  if (vBackdrop == null || vExtent == null || !validBackdropWidth(vExtent.width)) {
    return pPlan;
  }

  return pPlan.copyWith(
    backdrop: vBackdrop.copyWith(x: vExtent.left, y: vExtent.top, width: vExtent.width),
  );
}

HousePlan clearBackdropIn(HousePlan pPlan) => pPlan.copyWith(clearBackdrop: true);

/// Longueur saisie en mètres ramenée en millimètres ; null si ce n'est pas un nombre ou si elle sort
/// des largeurs acceptées.
int? parseBackdropMeters(String pText) {
  final vValue = double.tryParse(pText.trim().replaceAll(',', '.'));
  if (vValue == null || !vValue.isFinite) {
    return null;
  }
  final vMillimeters = (vValue * 1000).round();

  return validBackdropWidth(vMillimeters) ? vMillimeters : null;
}
