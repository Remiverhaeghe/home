/// Vue isométrique du plan : projection des pièces et placement des étages, sans Flutter.
/// Les longueurs restent en millimètres ; `u` va vers la droite de l'écran et `v` vers le bas.
library;

import 'dart:math' as math;

import 'house_plan.dart';

/// Hauteur des murs dessinés : bas, pour qu'on voie l'intérieur des pièces.
const isoWall = 900.0;

/// Espace vertical entre deux étages dessinés l'un au-dessus de l'autre.
const isoGap = 1500.0;

final _cos30 = math.sqrt(3) / 2;

class IsoPoint {
  const IsoPoint(this.u, this.v);

  final double u;
  final double v;
}

/// Projection isométrique d'un point du plan, [pZ] étant la hauteur au-dessus du sol.
IsoPoint isoProject(num pX, num pY, [num pZ = 0]) =>
    IsoPoint((pX - pY) * _cos30, (pX + pY) * 0.5 - pZ);

/// Un étage placé dans la vue : son décalage vertical et son encombrement une fois décalé.
class IsoFloor {
  const IsoFloor({
    required this.floor,
    required this.offset,
    required this.minU,
    required this.maxU,
    required this.minV,
    required this.maxV,
  });

  final int floor;
  final double offset;
  final double minU;
  final double maxU;
  final double minV;
  final double maxV;
}

/// Tous les étages, le plus haut en haut de la vue, séparés de [isoGap].
class IsoLayout {
  const IsoLayout(this.floors);

  final List<IsoFloor> floors;

  bool get isEmpty => floors.isEmpty;
  double get minU => floors.map((pFloor) => pFloor.minU).reduce(math.min);
  double get maxU => floors.map((pFloor) => pFloor.maxU).reduce(math.max);
  double get minV => floors.map((pFloor) => pFloor.minV).reduce(math.min);
  double get maxV => floors.map((pFloor) => pFloor.maxV).reduce(math.max);
  double get width => maxU - minU;
  double get height => maxV - minV;

  IsoFloor? floorAt(int pFloor) => floors.where((pItem) => pItem.floor == pFloor).firstOrNull;

  /// Point du plan sur l'étage donné, dans le repère de la vue.
  IsoPoint point(IsoFloor pFloor, num pX, num pY, [num pZ = 0]) {
    final vPoint = isoProject(pX, pY, pZ);

    return IsoPoint(vPoint.u, vPoint.v + pFloor.offset);
  }

  /// Les quatre coins d'une zone au sol, dans le sens horaire à l'écran.
  List<IsoPoint> top(IsoFloor pFloor, PlanZone pZone) => [
    point(pFloor, pZone.x, pZone.y),
    point(pFloor, pZone.right, pZone.y),
    point(pFloor, pZone.right, pZone.bottom),
    point(pFloor, pZone.x, pZone.bottom),
  ];
}

/// Place les étages : le plus haut d'abord, chacun sous le précédent.
IsoLayout isoLayout(HousePlan pPlan) {
  final vFloors = pPlan.floors.reversed.toList();
  final rFloors = <IsoFloor>[];
  var vCursor = 0.0;
  for (final vLevel in vFloors) {
    var vMinU = double.infinity;
    var vMaxU = double.negativeInfinity;
    var vMinV = double.infinity;
    var vMaxV = double.negativeInfinity;
    for (final vRoom in pPlan.roomsOn(vLevel)) {
      for (final vZone in vRoom.zones) {
        for (final vCorner in [
          isoProject(vZone.x, vZone.y, isoWall),
          isoProject(vZone.right, vZone.y),
          isoProject(vZone.right, vZone.bottom),
          isoProject(vZone.x, vZone.bottom),
        ]) {
          vMinU = math.min(vMinU, vCorner.u);
          vMaxU = math.max(vMaxU, vCorner.u);
          vMinV = math.min(vMinV, vCorner.v);
          vMaxV = math.max(vMaxV, vCorner.v);
        }
      }
    }
    final vOffset = vCursor - vMinV;
    rFloors.add(
      IsoFloor(
        floor: vLevel,
        offset: vOffset,
        minU: vMinU,
        maxU: vMaxU,
        minV: vMinV + vOffset,
        maxV: vMaxV + vOffset,
      ),
    );
    vCursor = vMaxV + vOffset + isoGap;
  }

  return IsoLayout(rFloors);
}

bool _inside(List<IsoPoint> pPolygon, double pU, double pV) {
  var rInside = false;
  for (var vA = 0, vB = pPolygon.length - 1; vA < pPolygon.length; vB = vA++) {
    final vP = pPolygon[vA];
    final vQ = pPolygon[vB];
    if ((vP.v > pV) != (vQ.v > pV) && pU < (vQ.u - vP.u) * (pV - vP.v) / (vQ.v - vP.v) + vP.u) {
      rInside = !rInside;
    }
  }

  return rInside;
}

/// Pièce touchée au point (`pU`, `pV`) de la vue, null si le point tombe hors de toute pièce.
PlanRoom? isoRoomAt(HousePlan pPlan, IsoLayout pLayout, double pU, double pV) {
  for (final vFloor in pLayout.floors) {
    for (final vRoom in pPlan.roomsOn(vFloor.floor)) {
      for (final vZone in vRoom.zones) {
        if (_inside(pLayout.top(vFloor, vZone), pU, pV)) {
          return vRoom;
        }
      }
    }
  }

  return null;
}
