/// Coupe verticale d'une pièce : la température le long d'une ligne de la pièce, du sol au plafond.
/// Le long de la ligne, c'est le champ de chaleur du plan ; en hauteur, l'air chaud monte, d'un
/// écart estimé par mètre de plafond (une estimation, pas une mesure).
library;

import 'dart:math' show max;
import 'dart:typed_data';

import 'heat_field.dart';
import 'house_plan.dart';
import 'room_ceiling.dart';

/// Écart de température estimé entre le sol et le plafond, par mètre de hauteur, en °C.
const heatStratPerMeter = 0.3;

/// Hauteur sous plafond supposée quand la fiche de la pièce n'en donne pas, en mètres.
const heatDefaultCeiling = 2.5;

/// Une coupe échantillonnée : `cols` colonnes sur la largeur de la pièce, `rows` lignes du plafond
/// (ligne 0) au sol. `NaN` là où la ligne de coupe sort de la pièce.
class HeatSlice {
  const HeatSlice({
    required this.cols,
    required this.rows,
    required this.width,
    required this.height,
    required this.line,
    required this.values,
    required this.columnHeights,
  });

  final int cols;
  final int rows;

  /// Largeur de la pièce le long de la coupe, en millimètres.
  final int width;

  /// Hauteur de la pièce à son point le plus haut, en millimètres.
  final int height;

  /// Hauteur du plafond au-dessus de chaque colonne, en millimètres : toutes égales sous un plafond
  /// plat, décroissantes sous un rampant.
  final Float64List columnHeights;

  /// Ordonnée du plan où passe la coupe, en millimètres.
  final int line;
  final Float64List values;

  double? valueAt(int pCol, int pRow) {
    if (pCol < 0 || pRow < 0 || pCol >= cols || pRow >= rows) {
      return null;
    }
    final vValue = values[pRow * cols + pCol];

    return vValue.isNaN ? null : vValue;
  }
}

/// Coupe d'une pièce, prise à mi-profondeur de sa première zone, d'un bord à l'autre de la pièce.
/// La hauteur vient du plafond saisi `shape` (plat ou en rampant), sinon de `ceiling`, sinon de la
/// hauteur supposée. Sous un rampant, les cases au-dessus du plafond n'ont pas de valeur.
/// Le sol d'une pièce sans mesure ni champ n'a pas de valeur : la coupe est alors vide.
HeatSlice heatSlice(
  HeatField pField,
  PlanRoom pRoom, {
  double? ceiling,
  RoomCeiling? shape,
  int cols = 60,
  int rows = 24,
}) {
  final vFlat = shape?.high ?? ceiling ?? heatDefaultCeiling;
  final vLine = pRoom.zones.first.y + pRoom.zones.first.depth ~/ 2;
  final vWidth = pRoom.right - pRoom.left;
  final vHeights = Float64List(cols);
  var vTallest = 0.0;
  for (var vCol = 0; vCol < cols; vCol++) {
    final vX = pRoom.left + ((vCol + 0.5) * vWidth / cols).round();
    vHeights[vCol] = (shape?.heightAt(pRoom, vX, vLine) ?? vFlat) * 1000;
    vTallest = max(vTallest, vHeights[vCol]);
  }
  final vValues = Float64List(cols * rows);
  for (var vCol = 0; vCol < cols; vCol++) {
    final vX = pRoom.left + ((vCol + 0.5) * vWidth / cols).round();
    final vBase = pField.at(vX, vLine);
    final vInside =
        vBase != null && pField.plan.roomAt(pField.floor, vX, vLine)?.name == pRoom.name;
    final vSpread = heatStratPerMeter * vHeights[vCol] / 1000;
    for (var vRow = 0; vRow < rows; vRow++) {
      // Hauteur de la case au-dessus du sol, en millimètres.
      final vZ = vTallest * (1 - (vRow + 0.5) / rows);
      if (!vInside || vZ > vHeights[vCol]) {
        vValues[vRow * cols + vCol] = double.nan;
        continue;
      }
      // 0 au sol, 1 au plafond de la colonne : le haut est plus chaud, la moyenne reste celle du
      // champ.
      vValues[vRow * cols + vCol] = vBase + (vZ / vHeights[vCol] - 0.5) * vSpread;
    }
  }

  return HeatSlice(
    cols: cols,
    rows: rows,
    width: max(vWidth, 1),
    height: vTallest.round(),
    line: vLine,
    values: vValues,
    columnHeights: vHeights,
  );
}
