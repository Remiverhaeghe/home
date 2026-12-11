/// Pose, déplacement et réglage des éléments du plan (voir `plan_items.dart`).
library;

import 'house_plan.dart';
import 'plan_items.dart';

/// Point d'un mur le plus proche, à moins de [planSnapDistance] : les ouvertures s'y collent. Le
/// sens est 0 pour un mur du haut ou du bas et 90 pour un mur de côté. Null s'il n'y a pas de mur
/// assez près.
({int x, int y, int rotation})? wallSpot(HousePlan pPlan, int pFloor, int pX, int pY) {
  var vBest = planSnapDistance * planSnapDistance + 1;
  ({int x, int y, int rotation})? vFound;
  PlanZone? vFoundZone;
  for (final vRoom in pPlan.roomsOn(pFloor)) {
    for (final vZone in vRoom.zones) {
      final vAlongX = pX.clamp(vZone.x, vZone.right);
      final vAlongY = pY.clamp(vZone.y, vZone.bottom);
      final vEdges = [
        (x: vAlongX, y: vZone.y, rotation: 0),
        (x: vAlongX, y: vZone.bottom, rotation: 0),
        (x: vZone.x, y: vAlongY, rotation: 90),
        (x: vZone.right, y: vAlongY, rotation: 90),
      ];
      for (final vEdge in vEdges) {
        final vDx = pX - vEdge.x;
        final vDy = pY - vEdge.y;
        final vDistance = vDx * vDx + vDy * vDy;
        if (vDistance < vBest) {
          vBest = vDistance;
          vFound = vEdge;
          vFoundZone = vZone;
        }
      }
    }
  }
  if (vFound == null || vFoundZone == null) {
    return null;
  }

  // Le long du mur, on se cale sur la grille sans en sortir
  return vFound.rotation == 0
      ? (x: snapToGrid(vFound.x).clamp(vFoundZone.x, vFoundZone.right), y: vFound.y, rotation: 0)
      : (x: vFound.x, y: snapToGrid(vFound.y).clamp(vFoundZone.y, vFoundZone.bottom), rotation: 90);
}

/// Où poser l'élément pour un point et un sens demandés : sur un mur pour une ouverture, dans une
/// pièce pour le reste. Null quand le point ne convient pas.
({int x, int y, int rotation})? _spotFor(
  HousePlan pPlan,
  PlanItemKind pKind,
  int pFloor,
  int pX,
  int pY,
  int pRotation,
) {
  if (pKind.isOpening) {
    return wallSpot(pPlan, pFloor, pX, pY);
  }
  final vX = snapToGrid(pX);
  final vY = snapToGrid(pY);

  return pPlan.roomAt(pFloor, vX, vY) == null ? null : (x: vX, y: vY, rotation: pRotation);
}

int _nextItemId(HousePlan pPlan) =>
    pPlan.items.fold<int>(0, (pMax, pItem) => pItem.id > pMax ? pItem.id : pMax) + 1;

/// Pose un élément à la taille par défaut de son type. Un meuble doit tomber dans une pièce de
/// l'étage, une ouverture à moins de [planSnapDistance] d'un mur ; sinon le plan reste tel quel.
(HousePlan, PlanProblem?) addItemTo(
  HousePlan pPlan,
  PlanItemKind pKind, {
  required int floor,
  required int x,
  required int y,
  String label = '',
}) {
  final vSpot = _spotFor(pPlan, pKind, floor, x, y, 0);
  if (vSpot == null) {
    return (pPlan, PlanProblem.outsideRoom);
  }
  final vSize = pKind.defaultSize;
  final vItem = PlanItem(
    id: _nextItemId(pPlan),
    kind: pKind,
    floor: floor,
    x: vSpot.x,
    y: vSpot.y,
    width: vSize.width,
    depth: vSize.depth,
    rotation: vSpot.rotation,
    label: label.trim(),
  );

  return (pPlan.copyWith(items: [...pPlan.items, vItem]), null);
}

HousePlan _replaced(HousePlan pPlan, PlanItem pItem) => pPlan.copyWith(
  items: [
    for (final vOther in pPlan.items)
      if (vOther.id == pItem.id) pItem else vOther,
  ],
);

/// Déplace un élément au point donné, avec les mêmes règles qu'à la pose.
(HousePlan, PlanProblem?) moveItemIn(HousePlan pPlan, int pId, int pX, int pY) {
  final vItem = pPlan.itemById(pId);
  if (vItem == null) {
    return (pPlan, PlanProblem.unknownRoom);
  }
  final vSpot = _spotFor(pPlan, vItem.kind, vItem.floor, pX, pY, vItem.rotation);
  if (vSpot == null) {
    return (pPlan, PlanProblem.outsideRoom);
  }

  return (_replaced(pPlan, vItem.copyWith(x: vSpot.x, y: vSpot.y, rotation: vSpot.rotation)), null);
}

/// Tourne un meuble d'un quart de tour. Une ouverture garde le sens de son mur.
HousePlan rotateItemIn(HousePlan pPlan, int pId) {
  final vItem = pPlan.itemById(pId);
  if (vItem == null || vItem.kind.isOpening) {
    return pPlan;
  }

  return _replaced(pPlan, vItem.copyWith(rotation: (vItem.rotation + 90) % 360));
}

/// Nouvelle taille d'un élément ; l'épaisseur d'une ouverture ne change pas.
(HousePlan, PlanProblem?) resizeItemIn(HousePlan pPlan, int pId, int pWidth, int pDepth) {
  final vItem = pPlan.itemById(pId);
  if (vItem == null) {
    return (pPlan, PlanProblem.unknownRoom);
  }
  final vDepth = vItem.kind.isOpening ? vItem.depth : pDepth;
  if (!validItemSide(pWidth) || !validItemSide(vDepth)) {
    return (pPlan, PlanProblem.badSize);
  }

  return (_replaced(pPlan, vItem.copyWith(width: pWidth, depth: vDepth)), null);
}

/// Copie d'un élément, décalée pour ne pas le masquer : de soixante centimètres en diagonale pour un
/// meuble, d'un mètre le long du mur pour une ouverture. Refusée quand la copie sortirait de la
/// pièce ou du mur.
(HousePlan, PlanProblem?) duplicateItemIn(HousePlan pPlan, int pId) {
  final vItem = pPlan.itemById(pId);
  if (vItem == null) {
    return (pPlan, PlanProblem.unknownRoom);
  }
  final vAlongX = vItem.rotation == 0;
  final vSpot = _spotFor(
    pPlan,
    vItem.kind,
    vItem.floor,
    vItem.kind.isOpening ? vItem.x + (vAlongX ? 1000 : 0) : vItem.x + 600,
    vItem.kind.isOpening ? vItem.y + (vAlongX ? 0 : 1000) : vItem.y + 600,
    vItem.rotation,
  );
  if (vSpot == null) {
    return (pPlan, PlanProblem.outsideRoom);
  }
  final vCopy = PlanItem(
    id: _nextItemId(pPlan),
    kind: vItem.kind,
    floor: vItem.floor,
    x: vSpot.x,
    y: vSpot.y,
    width: vItem.width,
    depth: vItem.depth,
    rotation: vSpot.rotation,
    label: vItem.label,
  );

  return (pPlan.copyWith(items: [...pPlan.items, vCopy]), null);
}

HousePlan relabelItemIn(HousePlan pPlan, int pId, String pLabel) {
  final vItem = pPlan.itemById(pId);

  return vItem == null ? pPlan : _replaced(pPlan, vItem.copyWith(label: pLabel.trim()));
}

HousePlan removeItemFrom(HousePlan pPlan, int pId) => pPlan.copyWith(
  items: [
    for (final vItem in pPlan.items)
      if (vItem.id != pId) vItem,
  ],
);

/// Premier emplacement pour un élément ajouté depuis la liste : au centre de la pièce [room] ou, à
/// défaut, de la première pièce de l'étage pour un meuble, au milieu de son mur du haut pour une ouverture, décalé selon ce qui y
/// est déjà pour que des ajouts successifs ne se superposent pas. Null si l'étage n'a pas de pièce.
({int x, int y})? itemDropSpot(
  HousePlan pPlan,
  int pFloor,
  PlanItemKind pKind, {
  String? room,
}) {
  final vRoom = room == null ? pPlan.roomsOn(pFloor).firstOrNull : pPlan.roomNamed(room);
  if (vRoom == null) {
    return null;
  }
  final vZone = vRoom.zones.first;
  final vCount = pPlan
      .itemsIn(vRoom.name)
      .where((pItem) => pItem.kind.isOpening == pKind.isOpening)
      .length;
  final vMiddle = vZone.x + vZone.width ~/ 2;
  if (pKind.isOpening) {
    const vSteps = [0, 1, -1, 2, -2];

    return (x: (vMiddle + vSteps[vCount % 5] * 900).clamp(vZone.x, vZone.right), y: vZone.y);
  }

  return (
    x: (vMiddle + (vCount % 4 - 1) * 600).clamp(vZone.x, vZone.right - 1),
    y: (vZone.y + vZone.depth ~/ 2 + (vCount ~/ 4) * 600).clamp(vZone.y, vZone.bottom - 1),
  );
}

/// Longueur saisie en mètres (« 0,9 » ou « 0.9 ») ramenée en millimètres ; null si ce n'est pas un
/// nombre ou si elle sort des côtés acceptés pour un élément.
int? parseItemMeters(String pText) {
  final vValue = double.tryParse(pText.trim().replaceAll(',', '.'));
  if (vValue == null || !vValue.isFinite) {
    return null;
  }
  final vMillimeters = (vValue * 1000).round();

  return validItemSide(vMillimeters) ? vMillimeters : null;
}
