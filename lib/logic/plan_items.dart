/// Meubles, ouvertures et équipements posés sur le plan pour mieux voir la pièce : tables, chaises,
/// canapé, escalier, clim, poêle, portes et fenêtres. Longueurs en millimètres entiers, comme le
/// reste du plan ; la position est le centre de l'élément.
library;

/// Ce qu'on peut poser sur le plan.
enum PlanItemKind {
  rectTable,
  roundTable,
  chair,
  sofa,
  bed,
  shelf,
  stairs,
  airConditioner,
  pelletStove,
  door,
  doubleDoor,
  window,
  frenchDoor,
  bayWindow,
  other,
}

/// Côtés acceptés pour un élément : de dix centimètres à vingt mètres.
const planItemMinSide = 100;
const planItemMaxSide = 20000;

/// Épaisseur dessinée d'une ouverture dans le mur.
const planOpeningDepth = 100;

/// Rotations possibles, en degrés.
const planItemRotations = [0, 90, 180, 270];

bool validItemSide(int pSide) => pSide >= planItemMinSide && pSide <= planItemMaxSide;

extension PlanItemKindInfo on PlanItemKind {
  /// Une ouverture se pose sur un mur et suit son sens ; le reste se pose dans une pièce.
  bool get isOpening => switch (this) {
    PlanItemKind.door ||
    PlanItemKind.doubleDoor ||
    PlanItemKind.window ||
    PlanItemKind.frenchDoor ||
    PlanItemKind.bayWindow => true,
    _ => false,
  };

  /// Taille posée par défaut : largeur et profondeur avant rotation.
  ({int width, int depth}) get defaultSize => switch (this) {
    PlanItemKind.rectTable => (width: 1600, depth: 800),
    PlanItemKind.roundTable => (width: 1000, depth: 1000),
    PlanItemKind.chair => (width: 450, depth: 450),
    PlanItemKind.sofa => (width: 2000, depth: 900),
    PlanItemKind.bed => (width: 1600, depth: 2000),
    PlanItemKind.shelf => (width: 800, depth: 300),
    PlanItemKind.stairs => (width: 900, depth: 2400),
    PlanItemKind.airConditioner => (width: 900, depth: 250),
    PlanItemKind.pelletStove => (width: 500, depth: 500),
    PlanItemKind.door => (width: 900, depth: planOpeningDepth),
    PlanItemKind.doubleDoor => (width: 1600, depth: planOpeningDepth),
    PlanItemKind.window => (width: 1200, depth: planOpeningDepth),
    PlanItemKind.frenchDoor => (width: 1000, depth: planOpeningDepth),
    PlanItemKind.bayWindow => (width: 2400, depth: planOpeningDepth),
    PlanItemKind.other => (width: 600, depth: 600),
  };
}

/// Un élément posé : sa place est son centre, [width] et [depth] sont donnés avant rotation.
class PlanItem {
  const PlanItem({
    required this.id,
    required this.kind,
    required this.floor,
    required this.x,
    required this.y,
    required this.width,
    required this.depth,
    this.rotation = 0,
    this.label = '',
  });

  final int id;
  final PlanItemKind kind;
  final int floor;
  final int x;
  final int y;
  final int width;
  final int depth;

  /// Quart de tour : 0, 90, 180 ou 270 degrés.
  final int rotation;

  /// Nom libre, surtout pour « Autre ».
  final String label;

  bool get turned => rotation == 90 || rotation == 270;

  /// Largeur et profondeur occupées sur le plan une fois tourné.
  int get footprintWidth => turned ? depth : width;
  int get footprintDepth => turned ? width : depth;

  PlanItem copyWith({int? x, int? y, int? width, int? depth, int? rotation, String? label}) =>
      PlanItem(
        id: id,
        kind: kind,
        floor: floor,
        x: x ?? this.x,
        y: y ?? this.y,
        width: width ?? this.width,
        depth: depth ?? this.depth,
        rotation: rotation ?? this.rotation,
        label: label ?? this.label,
      );

  PlanItem moved(int pDx, int pDy) => copyWith(x: x + pDx, y: y + pDy);
}

Map<String, Object?> itemJson(PlanItem pItem) => {
  'id': pItem.id,
  'kind': pItem.kind.name,
  'floor': pItem.floor,
  'x': pItem.x,
  'y': pItem.y,
  'width': pItem.width,
  'depth': pItem.depth,
  if (pItem.rotation != 0) 'rotation': pItem.rotation,
  if (pItem.label.isNotEmpty) 'label': pItem.label,
};

/// Relit les éléments d'un fichier. Un élément abîmé (type inconnu, taille hors limites, rotation
/// qui n'est pas un quart de tour) est ignoré ; un numéro déjà pris est remplacé par un neuf.
List<PlanItem> parseItems(Object? pRaw) {
  if (pRaw is! List) {
    return const [];
  }
  final rItems = <PlanItem>[];
  final vTaken = <int>{};
  for (final vRaw in pRaw) {
    if (vRaw is! Map<String, dynamic>) {
      continue;
    }
    final vKind = PlanItemKind.values.where((pKind) => pKind.name == vRaw['kind']).firstOrNull;
    final vId = vRaw['id'];
    final vFloor = vRaw['floor'];
    final vX = vRaw['x'];
    final vY = vRaw['y'];
    final vWidth = vRaw['width'];
    final vDepth = vRaw['depth'];
    final vRotation = vRaw['rotation'] ?? 0;
    if (vKind == null ||
        vId is! int ||
        vFloor is! int ||
        vX is! int ||
        vY is! int ||
        vWidth is! int ||
        vDepth is! int ||
        vRotation is! int ||
        !validItemSide(vWidth) ||
        !validItemSide(vDepth) ||
        !planItemRotations.contains(vRotation)) {
      continue;
    }
    final vFree = vTaken.contains(vId)
        ? vTaken.fold<int>(vId, (pMax, pOther) => pOther > pMax ? pOther : pMax) + 1
        : vId;
    vTaken.add(vFree);
    rItems.add(
      PlanItem(
        id: vFree,
        kind: vKind,
        floor: vFloor,
        x: vX,
        y: vY,
        width: vWidth,
        depth: vDepth,
        rotation: vRotation,
        label: vRaw['label'] is String ? (vRaw['label'] as String).trim() : '',
      ),
    );
  }

  return rItems;
}
