/// Le plafond d'une pièce : plat, ou en rampant qui descend vers un de ses murs. Hauteurs en mètres.
library;

import 'dart:math' show max;

import 'house_plan.dart';

/// Le mur sous lequel le plafond est le plus bas, côté gauche, droit, haut ou bas du plan.
enum CeilingSide { left, right, top, bottom }

/// Hauteur sous plafond : `high` au mur le plus haut ; avec `low` et `lowSide`, le plafond descend
/// en ligne droite jusqu'à `low` au mur du côté `lowSide` (un rampant). Sans eux, il est plat.
class RoomCeiling {
  const RoomCeiling({required this.high, this.low, this.lowSide});

  final double high;
  final double? low;
  final CeilingSide? lowSide;

  /// Vrai pour un vrai rampant : un mur bas et une hauteur basse inférieure à la haute.
  bool get isSloped => low != null && lowSide != null && low! < high;

  /// Hauteur du plafond à ce point du plan, en mètres.
  double heightAt(PlanRoom pRoom, int pX, int pY) {
    if (!isSloped) {
      return high;
    }
    final vWidth = max(pRoom.right - pRoom.left, 1);
    final vDepth = max(pRoom.bottom - pRoom.top, 1);
    // Part du chemin du mur bas vers le mur haut, de 0 à 1.
    final vShare = switch (lowSide!) {
      CeilingSide.left => (pX - pRoom.left) / vWidth,
      CeilingSide.right => (pRoom.right - pX) / vWidth,
      CeilingSide.top => (pY - pRoom.top) / vDepth,
      CeilingSide.bottom => (pRoom.bottom - pY) / vDepth,
    }.clamp(0.0, 1.0);

    return low! + (high - low!) * vShare;
  }

  RoomCeiling copyWith({double? high, double? low, CeilingSide? lowSide}) =>
      RoomCeiling(high: high ?? this.high, low: low ?? this.low, lowSide: lowSide ?? this.lowSide);
}

/// Hauteurs acceptées, en mètres : de quoi couvrir un rampant très bas comme un double volume.
const ceilingMin = 0.3;
const ceilingMax = 8.0;

/// Plafond normalisé : hauteurs dans les bornes, un rampant qui ne descend pas devient un plafond
/// plat, une hauteur haute hors bornes donne null.
RoomCeiling? normalizedCeiling(RoomCeiling pCeiling) {
  if (pCeiling.high < ceilingMin || pCeiling.high > ceilingMax) {
    return null;
  }
  final vLow = pCeiling.low;
  if (vLow == null || pCeiling.lowSide == null || vLow < ceilingMin || vLow >= pCeiling.high) {
    return RoomCeiling(high: pCeiling.high);
  }

  return pCeiling;
}

Map<String, Object> ceilingJson(RoomCeiling pCeiling) => {
  'high': pCeiling.high,
  if (pCeiling.isSloped) 'low': pCeiling.low!,
  if (pCeiling.isSloped) 'lowSide': pCeiling.lowSide!.name,
};

RoomCeiling? ceilingFromJson(Object? pRaw) {
  if (pRaw is! Map<String, dynamic>) {
    return null;
  }
  final vHigh = pRaw['high'];
  final vLow = pRaw['low'];
  final vSideName = pRaw['lowSide'];
  if (vHigh is! num) {
    return null;
  }
  final vSide = CeilingSide.values.where((pSide) => pSide.name == vSideName).firstOrNull;

  return normalizedCeiling(
    RoomCeiling(high: vHigh.toDouble(), low: vLow is num ? vLow.toDouble() : null, lowSide: vSide),
  );
}

/// Pose le plafond d'une pièce, ou le retire avec null. Une pièce inconnue ou un plafond hors
/// bornes laisse le plan tel quel.
HousePlan setCeilingIn(HousePlan pPlan, String pRoom, RoomCeiling? pCeiling) {
  final vRoom = pPlan.roomNamed(pRoom);
  final vCeiling = pCeiling == null ? null : normalizedCeiling(pCeiling);
  if (vRoom == null || (pCeiling != null && vCeiling == null)) {
    return pPlan;
  }

  return pPlan.copyWith(
    rooms: [
      for (final vOther in pPlan.rooms)
        vOther.name == pRoom
            ? vOther.copyWith(ceiling: vCeiling, clearCeiling: vCeiling == null)
            : vOther,
    ],
  );
}

/// Hauteur saisie en mètres (« 2,5 » ou « 2.5 ») ; null si ce n'est pas un nombre dans les bornes.
double? parseCeilingHeight(String pText) {
  final vValue = double.tryParse(pText.trim().replaceAll(',', '.'));

  return vValue != null && vValue.isFinite && vValue >= ceilingMin && vValue <= ceilingMax
      ? vValue
      : null;
}
