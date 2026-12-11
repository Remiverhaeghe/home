/// Image posée sous le plan, par exemple le schéma à main levée de la maison, pour y caler les
/// pièces. Longueurs en millimètres entiers, comme le reste du plan ; l'image elle-même vit dans un
/// fichier à part.
library;

/// Transparence permise : de un dixième à l'opacité pleine.
const backdropMinOpacity = 0.1;
const backdropMaxOpacity = 1.0;

/// Rapport hauteur sur largeur accepté pour une image.
const backdropMinAspect = 0.05;
const backdropMaxAspect = 20.0;

class PlanBackdrop {
  const PlanBackdrop({
    required this.floor,
    required this.x,
    required this.y,
    required this.width,
    required this.aspect,
    this.opacity = 0.5,
  });

  /// Étage sur lequel l'image s'affiche.
  final int floor;

  /// Coin haut gauche, et largeur sur le plan ; la hauteur se déduit de [aspect].
  final int x;
  final int y;
  final int width;

  /// Hauteur divisée par largeur de l'image d'origine.
  final double aspect;
  final double opacity;

  int get depth => (width * aspect).round();

  PlanBackdrop copyWith({int? x, int? y, int? width, double? opacity}) => PlanBackdrop(
    floor: floor,
    x: x ?? this.x,
    y: y ?? this.y,
    width: width ?? this.width,
    aspect: aspect,
    opacity: opacity ?? this.opacity,
  );
}

Map<String, Object?> backdropJson(PlanBackdrop pBackdrop) => {
  'floor': pBackdrop.floor,
  'x': pBackdrop.x,
  'y': pBackdrop.y,
  'width': pBackdrop.width,
  'aspect': pBackdrop.aspect,
  'opacity': pBackdrop.opacity,
};

/// Relit l'image du fichier ; null quand elle est absente ou abîmée.
PlanBackdrop? parseBackdrop(Object? pRaw) {
  if (pRaw is! Map<String, dynamic>) {
    return null;
  }
  final vFloor = pRaw['floor'];
  final vX = pRaw['x'];
  final vY = pRaw['y'];
  final vWidth = pRaw['width'];
  final vAspect = pRaw['aspect'];
  final vOpacity = pRaw['opacity'] ?? 0.5;
  if (vFloor is! int ||
      vX is! int ||
      vY is! int ||
      vWidth is! int ||
      vWidth < 500 ||
      vWidth > 100000 ||
      vAspect is! num ||
      vOpacity is! num ||
      vAspect < backdropMinAspect ||
      vAspect > backdropMaxAspect) {
    return null;
  }

  return PlanBackdrop(
    floor: vFloor,
    x: vX,
    y: vY,
    width: vWidth,
    aspect: vAspect.toDouble(),
    opacity: vOpacity.toDouble().clamp(backdropMinOpacity, backdropMaxOpacity).toDouble(),
  );
}
