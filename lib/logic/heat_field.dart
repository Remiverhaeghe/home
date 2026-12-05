/// Champ de chaleur d'un étage : la température estimée en tout point des pièces, d'après les
/// capteurs posés. Les murs coupent le champ (un capteur pèse six fois plus dans sa propre pièce),
/// un foyer allumé (poêle) ajoute une bosse locale. Longueurs en millimètres, comme le plan.
library;

import 'dart:math' show exp, pow;
import 'dart:typed_data';

import 'house_plan.dart';

/// Écart entre deux courbes du champ, en °C.
const heatContourStep = 0.5;

/// Poids d'un capteur de la même pièce que le point, contre 1 pour un capteur d'une autre pièce.
const heatSameRoomWeight = 6.0;

/// Terme ajouté au carré de la distance (en m²) pour qu'un point sur un capteur ne diverge pas.
const heatSoftening = 0.075;

/// Exposant de la distance dans la pondération.
const heatPower = 1.15;

/// Une mesure posée sur le plan : température d'un capteur à sa place.
class HeatPoint {
  const HeatPoint({required this.x, required this.y, required this.temp, required this.room});

  final int x;
  final int y;
  final double temp;

  /// Nom de la pièce où se trouve le capteur.
  final String room;
}

/// Un foyer qui chauffe autour de lui : poêle allumé, clim qui souffle.
class HeatSource {
  const HeatSource({required this.x, required this.y, this.boost = 3.2, this.radius = 1700});

  final int x;
  final int y;

  /// Degrés ajoutés au pied du foyer.
  final double boost;

  /// Écart type de la bosse, en millimètres.
  final int radius;
}

class HeatField {
  const HeatField({
    required this.plan,
    required this.floor,
    required this.points,
    this.sources = const [],
  });

  final HousePlan plan;
  final int floor;
  final List<HeatPoint> points;
  final List<HeatSource> sources;

  /// Température estimée au point, null hors de toute pièce ou sans aucune mesure.
  double? at(int pX, int pY) {
    final vRoom = plan.roomAt(floor, pX, pY);
    if (vRoom == null || points.isEmpty) {
      return null;
    }
    var vNum = 0.0;
    var vDen = 0.0;
    for (final vPoint in points) {
      final vDx = (pX - vPoint.x) / 1000;
      final vDy = (pY - vPoint.y) / 1000;
      final vWeight =
          pow(vDx * vDx + vDy * vDy + heatSoftening, -heatPower) *
          (vPoint.room == vRoom.name ? heatSameRoomWeight : 1.0);
      vNum += vWeight * vPoint.temp;
      vDen += vWeight;
    }
    var rTemp = vNum / vDen;
    for (final vSource in sources) {
      final vDx = (pX - vSource.x).toDouble();
      final vDy = (pY - vSource.y).toDouble();
      rTemp +=
          vSource.boost * exp(-(vDx * vDx + vDy * vDy) / (2 * vSource.radius * vSource.radius));
    }

    return rTemp;
  }
}

/// Le champ échantillonné sur une grille régulière ; `NaN` là où il n'y a pas de pièce.
class HeatGrid {
  const HeatGrid({
    required this.cols,
    required this.rows,
    required this.left,
    required this.top,
    required this.cell,
    required this.values,
  });

  final int cols;
  final int rows;
  final int left;
  final int top;

  /// Côté d'une cellule, en millimètres.
  final double cell;
  final Float64List values;

  /// Valeur de la cellule, null hors des pièces.
  double? valueAt(int pCol, int pRow) {
    if (pCol < 0 || pRow < 0 || pCol >= cols || pRow >= rows) {
      return null;
    }
    final vValue = values[pRow * cols + pCol];

    return vValue.isNaN ? null : vValue;
  }
}

/// Échantillonne le champ au centre de chaque cellule d'une grille de `pCols` colonnes qui couvre
/// le rectangle donné.
HeatGrid heatGrid(
  HeatField pField, {
  required int left,
  required int top,
  required int right,
  required int bottom,
  required int cols,
}) {
  final vCell = (right - left) / cols;
  final vRows = ((bottom - top) / vCell).ceil();
  final vValues = Float64List(cols * vRows);
  for (var vRow = 0; vRow < vRows; vRow++) {
    for (var vCol = 0; vCol < cols; vCol++) {
      final vTemp = pField.at(
        (left + (vCol + 0.5) * vCell).round(),
        (top + (vRow + 0.5) * vCell).round(),
      );
      vValues[vRow * cols + vCol] = vTemp ?? double.nan;
    }
  }

  return HeatGrid(cols: cols, rows: vRows, left: left, top: top, cell: vCell, values: vValues);
}

/// Une cellule posée sur une courbe : son niveau diffère de celui de sa voisine de droite ou du
/// dessous. `major` pour un changement de degré entier, `minor` pour un demi-degré.
class HeatContour {
  const HeatContour({required this.col, required this.row, required this.major});

  final int col;
  final int row;
  final bool major;
}

int _level(double pValue) => (pValue / heatContourStep).floor();

List<HeatContour> heatContours(HeatGrid pGrid) {
  final rContours = <HeatContour>[];
  for (var vRow = 0; vRow < pGrid.rows; vRow++) {
    for (var vCol = 0; vCol < pGrid.cols; vCol++) {
      final vHere = pGrid.valueAt(vCol, vRow);
      if (vHere == null) {
        continue;
      }
      var vChanged = false;
      var vMajor = false;
      for (final vOther in [pGrid.valueAt(vCol + 1, vRow), pGrid.valueAt(vCol, vRow + 1)]) {
        if (vOther != null && _level(vOther) != _level(vHere)) {
          vChanged = true;
          vMajor = vMajor || vOther.floor() != vHere.floor();
        }
      }
      if (vChanged) {
        rContours.add(HeatContour(col: vCol, row: vRow, major: vMajor));
      }
    }
  }

  return rContours;
}

/// Échelle de couleur du champ : nuit bleue au froid, ambre lumineux au chaud. Valeurs ARGB.
const _ramp = <(double, int, int, int)>[
  (10, 0x07, 0x0C, 0x1C),
  (14, 0x0E, 0x30, 0x6C),
  (17, 0x1E, 0x70, 0x8A),
  (20, 0xCE, 0x6E, 0x2E),
  (25, 0xFF, 0xCE, 0x60),
];

/// Bornes de l'échelle, en °C.
double get heatRampMin => _ramp.first.$1;
double get heatRampMax => _ramp.last.$1;

/// Couleur ARGB opaque d'une température ; au-delà des bornes, la couleur de la borne.
int heatRampColor(double pCelsius) {
  if (pCelsius <= _ramp.first.$1) {
    return _pack(_ramp.first.$2, _ramp.first.$3, _ramp.first.$4);
  }
  for (var vIndex = 1; vIndex < _ramp.length; vIndex++) {
    final vStop = _ramp[vIndex];
    if (pCelsius <= vStop.$1) {
      final vPrev = _ramp[vIndex - 1];
      final vShare = (pCelsius - vPrev.$1) / (vStop.$1 - vPrev.$1);

      return _pack(
        _mix(vPrev.$2, vStop.$2, vShare),
        _mix(vPrev.$3, vStop.$3, vShare),
        _mix(vPrev.$4, vStop.$4, vShare),
      );
    }
  }

  return _pack(_ramp.last.$2, _ramp.last.$3, _ramp.last.$4);
}

int _mix(int pFrom, int pTo, double pShare) => (pFrom + (pTo - pFrom) * pShare).round();

int _pack(int pR, int pG, int pB) => 0xFF000000 | (pR << 16) | (pG << 8) | pB;

/// Vrai pour une température assez chaude pour porter un texte sombre sur le champ.
bool heatIsWarm(double pCelsius) => pCelsius > 18.6;
