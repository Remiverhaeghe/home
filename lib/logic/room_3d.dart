/// Perspective dessinée à la main d'une pièce : une caméra qui tourne autour d'elle, sans
/// bibliothèque. Longueurs en millimètres, angles en radians. Le sol est le plan z = 0, le plafond
/// z = hauteur ; x et y sont ceux du plan de la maison.
library;

import 'dart:math' as math;

import 'house_plan.dart';
import 'plan_items.dart';

/// Un point de l'espace.
class Pt3 {
  const Pt3(this.x, this.y, this.z);

  final double x;
  final double y;
  final double z;
}

/// Un point à l'écran, avec sa profondeur : plus elle est grande, plus il est loin de l'œil.
class Projected {
  const Projected(this.dx, this.dy, this.depth);

  final double dx;
  final double dy;
  final double depth;
}

/// Angle de départ autour de la pièce, et inclinaison de départ vers le sol.
const room3dStartYaw = -0.6;
const room3dStartPitch = 0.75;

/// Inclinaison permise : presque à plat, ou presque à la verticale d'en haut.
const room3dMinPitch = 0.15;
const room3dMaxPitch = 1.45;

/// Radians de rotation par pixel de glissement.
const room3dTurnPerPixel = 0.01;

/// Où est l'œil : tourné de `yaw` autour de la verticale, incliné de `pitch` vers le sol.
class Camera3 {
  const Camera3({this.yaw = room3dStartYaw, this.pitch = room3dStartPitch});

  final double yaw;
  final double pitch;

  bool get isStart => yaw == room3dStartYaw && pitch == room3dStartPitch;

  /// La caméra après un glissement de `pDx` pixels à droite et `pDy` vers le bas : la pièce
  /// tourne dans le sens du doigt, et l'inclinaison reste dans ses bornes.
  Camera3 dragged(double pDx, double pDy) => Camera3(
    yaw: yaw + pDx * room3dTurnPerPixel,
    pitch: (pitch + pDy * room3dTurnPerPixel).clamp(room3dMinPitch, room3dMaxPitch),
  );

  /// Projette un point, `pCenter` étant le point regardé (centre de la pièce), `pRadius` le rayon de
  /// la pièce en millimètres et `pScale` les pixels par millimètre à la distance du centre.
  /// L'œil est à quatre rayons du centre : une perspective légère.
  Projected project(Pt3 pPoint, Pt3 pCenter, {required double radius, required double scale}) {
    final vX = pPoint.x - pCenter.x;
    final vY = pPoint.y - pCenter.y;
    final vZ = pPoint.z - pCenter.z;
    final vCosYaw = math.cos(yaw);
    final vSinYaw = math.sin(yaw);
    // Tourne autour de la verticale.
    final vRx = vX * vCosYaw - vY * vSinYaw;
    final vRy = vX * vSinYaw + vY * vCosYaw;
    // Incline vers l'œil : vRy devient la profondeur, vZ la hauteur à l'écran.
    final vCosPitch = math.cos(pitch);
    final vSinPitch = math.sin(pitch);
    final vUp = vZ * vCosPitch + vRy * vSinPitch;
    final vDepth = vRy * vCosPitch - vZ * vSinPitch;
    final vEye = 4 * radius;
    final vFactor = vEye / (vEye + vDepth);

    return Projected(vRx * vFactor * scale, -vUp * vFactor * scale, vDepth);
  }
}

/// Un pan de mur de la pièce : le segment de sol, du point A au point B, et la direction qui sort
/// de la pièce (un pas de -1, 0 ou 1 sur chaque axe).
class WallSegment {
  const WallSegment(this.ax, this.ay, this.bx, this.by, this.outX, this.outY);

  final int ax;
  final int ay;
  final int bx;
  final int by;
  final int outX;
  final int outY;

  int get midX => (ax + bx) ~/ 2;
  int get midY => (ay + by) ~/ 2;
}

/// Longueur au plus d'un pan de mur : de quoi suivre un contour en L sans trou.
const wallStep = 500;

/// Les murs du contour d'une pièce : chaque côté de zone découpé en pans de [wallStep] au plus, en
/// gardant ceux qui donnent sur l'extérieur de la pièce (les raccords entre zones n'ont pas de mur).
List<WallSegment> roomWalls(PlanRoom pRoom) {
  final rWalls = <WallSegment>[];
  for (final vZone in pRoom.zones) {
    final vSides = [
      (vZone.x, vZone.y, vZone.right, vZone.y, 0, -1),
      (vZone.x, vZone.bottom, vZone.right, vZone.bottom, 0, 1),
      (vZone.x, vZone.y, vZone.x, vZone.bottom, -1, 0),
      (vZone.right, vZone.y, vZone.right, vZone.bottom, 1, 0),
    ];
    for (final (vAx, vAy, vBx, vBy, vOutX, vOutY) in vSides) {
      final vLength = math.max((vBx - vAx).abs(), (vBy - vAy).abs());
      final vParts = (vLength / wallStep).ceil();
      for (var vPart = 0; vPart < vParts; vPart++) {
        final vFrom = vPart / vParts;
        final vTo = (vPart + 1) / vParts;
        final vSegment = WallSegment(
          (vAx + (vBx - vAx) * vFrom).round(),
          (vAy + (vBy - vAy) * vFrom).round(),
          (vAx + (vBx - vAx) * vTo).round(),
          (vAy + (vBy - vAy) * vTo).round(),
          vOutX,
          vOutY,
        );
        final vInside = pRoom.contains(vSegment.midX + vOutX, vSegment.midY + vOutY);
        if (!vInside) {
          rWalls.add(vSegment);
        }
      }
    }
  }

  return rWalls;
}

/// Hauteur du dessus d'un meuble dans la vue 3D, en millimètres au-dessus du sol. Une clim est
/// accrochée haut sur le mur : son bas est donné par [room3dItemBase].
double room3dItemTop(PlanItemKind pKind) => switch (pKind) {
  PlanItemKind.rectTable || PlanItemKind.roundTable => 750,
  PlanItemKind.chair => 900,
  PlanItemKind.sofa => 850,
  PlanItemKind.bed => 550,
  PlanItemKind.shelf => 1800,
  PlanItemKind.stairs => 1500,
  PlanItemKind.airConditioner => 2200,
  PlanItemKind.pelletStove => 1000,
  _ => 600,
};

/// Hauteur du bas d'un meuble : au sol, sauf la clim, fixée en haut du mur.
double room3dItemBase(PlanItemKind pKind) => pKind == PlanItemKind.airConditioner ? 1900 : 0;
