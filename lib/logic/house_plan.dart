/// Plan de la maison : un plan par étage où l'on pose les pièces, découpées en zones rectangulaires,
/// puis les appareils (capteurs, clims, poêle, Velux). Longueurs en millimètres entiers, origine en
/// haut à gauche de l'étage, x vers la droite et y vers le bas.
library;

import 'dart:convert';
import 'dart:math' show max, min, sqrt;

import 'house.dart';
import 'plan_backdrop.dart';
import 'plan_items.dart';
import 'plan_scenes.dart';
import 'room_ceiling.dart';

/// Version du fichier `plan-maison.json`.
const planFileVersion = 1;

/// Pas d'aimantation des pièces et des appareils : dix centimètres.
const planGrid = 100;

/// Distance en dessous de laquelle le bord d'une pièce se colle à celui d'une voisine.
const planSnapDistance = 250;

/// Côtés acceptés pour une zone : de cinquante centimètres à trente mètres.
const planMinSide = 500;
const planMaxSide = 30000;

/// Largeur de la rangée où se posent les pièces migrées, et espace entre deux pièces.
const _migrationRow = 14000;
const _migrationGap = 300;

/// Surface prise pour une pièce migrée sans surface saisie, en m².
const _migrationArea = 12.0;

int snapToGrid(int pValue, [int pGrid = planGrid]) => (pValue / pGrid).round() * pGrid;

/// Rectangle d'une pièce. Une pièce en L ou très grande se compose de plusieurs zones.
class PlanZone {
  const PlanZone({
    required this.x,
    required this.y,
    required this.width,
    required this.depth,
    this.name = '',
  });

  final int x;
  final int y;
  final int width;
  final int depth;

  /// Nom facultatif (« coin repas ») ; vide pour une pièce d'une seule zone.
  final String name;

  int get right => x + width;
  int get bottom => y + depth;

  bool contains(int pX, int pY) => pX >= x && pX < right && pY >= y && pY < bottom;

  /// Deux zones qui se touchent par un bord ne se chevauchent pas.
  bool overlaps(PlanZone pOther) =>
      x < pOther.right && pOther.x < right && y < pOther.bottom && pOther.y < bottom;

  PlanZone moved(int pDx, int pDy) =>
      PlanZone(x: x + pDx, y: y + pDy, width: width, depth: depth, name: name);

  PlanZone copyWith({int? x, int? y, int? width, int? depth, String? name}) => PlanZone(
    x: x ?? this.x,
    y: y ?? this.y,
    width: width ?? this.width,
    depth: depth ?? this.depth,
    name: name ?? this.name,
  );
}

class PlanRoom {
  const PlanRoom({
    required this.name,
    required this.floor,
    required this.zones,
    this.scenes = const [],
    this.ceiling,
  });

  final String name;
  final int floor;
  final List<PlanZone> zones;
  final List<PlanScene> scenes;

  /// Hauteur sous plafond, plate ou en rampant ; null tant qu'elle n'est pas saisie.
  final RoomCeiling? ceiling;

  /// Surface au sol en m².
  double get area => zones.fold(0, (pSum, pZone) => pSum + pZone.width * pZone.depth) / 1e6;

  int get left => zones.map((pZone) => pZone.x).reduce(min);
  int get top => zones.map((pZone) => pZone.y).reduce(min);
  int get right => zones.map((pZone) => pZone.right).reduce(max);
  int get bottom => zones.map((pZone) => pZone.bottom).reduce(max);

  bool contains(int pX, int pY) => zones.any((pZone) => pZone.contains(pX, pY));

  /// Vrai quand le point est dans une zone ou sur son bord : c'est là que se posent les ouvertures.
  bool touches(int pX, int pY) => zones.any(
    (pZone) => pX >= pZone.x && pX <= pZone.right && pY >= pZone.y && pY <= pZone.bottom,
  );

  PlanRoom copyWith({
    String? name,
    int? floor,
    List<PlanZone>? zones,
    List<PlanScene>? scenes,
    RoomCeiling? ceiling,
    bool clearCeiling = false,
  }) => PlanRoom(
    name: name ?? this.name,
    floor: floor ?? this.floor,
    zones: zones ?? this.zones,
    scenes: scenes ?? this.scenes,
    ceiling: clearCeiling ? null : ceiling ?? this.ceiling,
  );
}

/// Ce qu'on peut poser sur le plan.
enum PlanDeviceKind { sensor, clim, onecta, stove, relay }

/// Un appareil posé : son type, l'identifiant de sa source (nom du capteur, hôte de la clim, clé
/// Onecta, `poele`, nom du bouton) et sa place sur l'étage.
class PlacedDevice {
  const PlacedDevice({
    required this.kind,
    required this.ref,
    required this.floor,
    required this.x,
    required this.y,
  });

  final PlanDeviceKind kind;
  final String ref;
  final int floor;
  final int x;
  final int y;

  bool isSame(PlanDeviceKind pKind, String pRef) => kind == pKind && ref == pRef;

  PlacedDevice moved(int pDx, int pDy) =>
      PlacedDevice(kind: kind, ref: ref, floor: floor, x: x + pDx, y: y + pDy);

  PlacedDevice at(int pX, int pY) => PlacedDevice(kind: kind, ref: ref, floor: floor, x: pX, y: pY);
}

/// Pourquoi une pièce ne peut pas être créée ou modifiée.
enum PlanProblem { emptyName, duplicateName, badSize, overlap, unknownRoom, outsideRoom }

class HousePlan {
  const HousePlan({
    this.rooms = const [],
    this.devices = const [],
    this.items = const [],
    this.backdrop,
  });

  final List<PlanRoom> rooms;
  final List<PlacedDevice> devices;

  /// Meubles, ouvertures et équipements dessinés (voir `plan_items.dart`).
  final List<PlanItem> items;

  /// Image posée sous le plan pour y caler les pièces (voir `plan_backdrop.dart`).
  final PlanBackdrop? backdrop;

  bool get isEmpty => rooms.isEmpty;

  /// Étages qui ont au moins une pièce, du plus bas au plus haut.
  List<int> get floors => ({for (final vRoom in rooms) vRoom.floor}.toList()..sort());

  List<PlanRoom> roomsOn(int pFloor) => [
    for (final vRoom in rooms)
      if (vRoom.floor == pFloor) vRoom,
  ];

  PlanRoom? roomNamed(String pName) => rooms.where((pRoom) => pRoom.name == pName).firstOrNull;

  /// Pièce qui contient le point, null s'il tombe hors de toute pièce.
  PlanRoom? roomAt(int pFloor, int pX, int pY) =>
      roomsOn(pFloor).where((pRoom) => pRoom.contains(pX, pY)).firstOrNull;

  /// Zone qui contient le point, null s'il tombe hors de toute pièce.
  PlanZone? zoneAt(int pFloor, int pX, int pY) {
    final vRoom = roomAt(pFloor, pX, pY);

    return vRoom?.zones.where((pZone) => pZone.contains(pX, pY)).firstOrNull;
  }

  /// Pièce où se trouve l'appareil, null s'il est hors de toute pièce.
  PlanRoom? roomOf(PlacedDevice pDevice) => roomAt(pDevice.floor, pDevice.x, pDevice.y);

  /// Zone où se trouve l'appareil.
  PlanZone? zoneOf(PlacedDevice pDevice) => zoneAt(pDevice.floor, pDevice.x, pDevice.y);

  List<PlacedDevice> devicesIn(String pRoom, {PlanZone? zone}) {
    final vRoom = roomNamed(pRoom);
    if (vRoom == null) {
      return const [];
    }

    return [
      for (final vDevice in devices)
        if (vDevice.floor == vRoom.floor &&
            (zone == null
                ? vRoom.contains(vDevice.x, vDevice.y)
                : zone.contains(vDevice.x, vDevice.y)))
          vDevice,
    ];
  }

  PlacedDevice? deviceOf(PlanDeviceKind pKind, String pRef) =>
      devices.where((pDevice) => pDevice.isSame(pKind, pRef)).firstOrNull;

  /// Éléments posés dans la pièce ou sur ses murs.
  List<PlanItem> itemsIn(String pRoom) {
    final vRoom = roomNamed(pRoom);
    if (vRoom == null) {
      return const [];
    }

    return [
      for (final vItem in items)
        if (vItem.floor == vRoom.floor && vRoom.touches(vItem.x, vItem.y)) vItem,
    ];
  }

  PlanItem? itemById(int pId) => items.where((pItem) => pItem.id == pId).firstOrNull;

  HousePlan copyWith({
    List<PlanRoom>? rooms,
    List<PlacedDevice>? devices,
    List<PlanItem>? items,
    PlanBackdrop? backdrop,
    bool clearBackdrop = false,
  }) => HousePlan(
    rooms: rooms ?? this.rooms,
    devices: devices ?? this.devices,
    items: items ?? this.items,
    backdrop: clearBackdrop ? null : backdrop ?? this.backdrop,
  );
}

/// Nom de pièce accepté : non vide et pas déjà pris, la casse ne comptant pas.
PlanProblem? roomNameProblem(HousePlan pPlan, String pName, {String? except}) {
  final vName = pName.trim();
  if (vName.isEmpty) {
    return PlanProblem.emptyName;
  }
  final vTaken = pPlan.rooms.any(
    (pRoom) => pRoom.name != except && pRoom.name.toLowerCase() == vName.toLowerCase(),
  );

  return vTaken ? PlanProblem.duplicateName : null;
}

bool validSide(int pSide) => pSide >= planMinSide && pSide <= planMaxSide;

/// Longueur saisie en mètres (« 4,5 » ou « 4.5 ») ramenée en millimètres ; null si ce n'est pas un
/// nombre ou si elle sort des côtés acceptés.
int? parseMeters(String pText) {
  final vValue = double.tryParse(pText.trim().replaceAll(',', '.'));
  if (vValue == null || !vValue.isFinite) {
    return null;
  }
  final vMillimeters = (vValue * 1000).round();

  return validSide(vMillimeters) ? vMillimeters : null;
}

/// Vrai quand [pZones] ne chevauche aucune autre pièce de l'étage, [except] mise à part.
bool isFree(HousePlan pPlan, int pFloor, List<PlanZone> pZones, {String? except}) {
  for (final vRoom in pPlan.roomsOn(pFloor)) {
    if (vRoom.name == except) {
      continue;
    }
    for (final vZone in vRoom.zones) {
      if (pZones.any(vZone.overlaps)) {
        return false;
      }
    }
  }

  return true;
}

/// Premier emplacement libre d'un rectangle de la taille donnée, en parcourant l'étage de haut en
/// bas puis de gauche à droite par pas de cinquante centimètres.
({int x, int y}) freeSpot(HousePlan pPlan, int pFloor, int pWidth, int pDepth) {
  const vStep = 500;
  for (var vY = 0; vY <= 40000; vY += vStep) {
    for (var vX = 0; vX <= 40000; vX += vStep) {
      final vZone = PlanZone(x: vX, y: vY, width: pWidth, depth: pDepth);
      if (isFree(pPlan, pFloor, [vZone])) {
        return (x: vX, y: vY);
      }
    }
  }

  return (x: 0, y: 0);
}

/// Ajoute une pièce d'une zone, posée au premier emplacement libre. Renvoie le plan inchangé et le
/// motif du refus quand le nom ou les dimensions ne vont pas.
(HousePlan, PlanProblem?) addRoomTo(
  HousePlan pPlan, {
  required String name,
  required int floor,
  required int width,
  required int depth,
}) {
  final vProblem = roomNameProblem(pPlan, name);
  if (vProblem != null) {
    return (pPlan, vProblem);
  }
  if (!validSide(width) || !validSide(depth)) {
    return (pPlan, PlanProblem.badSize);
  }
  final vSpot = freeSpot(pPlan, floor, width, depth);
  final vRoom = PlanRoom(
    name: name.trim(),
    floor: floor,
    zones: [PlanZone(x: vSpot.x, y: vSpot.y, width: width, depth: depth)],
  );

  return (pPlan.copyWith(rooms: [...pPlan.rooms, vRoom]), null);
}

/// Range une scène dans une pièce : une scène du même nom (à la casse près) est remplacée, sinon
/// elle s'ajoute tant que la pièce n'en garde pas déjà [maxScenesPerRoom]. Une scène sans nom, une
/// pièce inconnue ou une pièce pleine laissent le plan tel quel.
HousePlan saveSceneIn(HousePlan pPlan, String pRoom, PlanScene pScene) {
  final vScene = pScene.normalized();
  final vRoom = pPlan.roomNamed(pRoom);
  if (vScene == null || vRoom == null) {
    return pPlan;
  }
  final vKey = vScene.name.toLowerCase();
  final vExists = vRoom.scenes.any((pOther) => pOther.name.toLowerCase() == vKey);
  if (!vExists && vRoom.scenes.length >= maxScenesPerRoom) {
    return pPlan;
  }
  final vScenes = vExists
      ? [for (final vOther in vRoom.scenes) vOther.name.toLowerCase() == vKey ? vScene : vOther]
      : [...vRoom.scenes, vScene];

  return pPlan.copyWith(
    rooms: [
      for (final vOther in pPlan.rooms)
        vOther.name == vRoom.name ? vOther.copyWith(scenes: vScenes) : vOther,
    ],
  );
}

/// Retire une scène d'une pièce, repérée par son nom.
HousePlan removeSceneFrom(HousePlan pPlan, String pRoom, String pName) {
  final vRoom = pPlan.roomNamed(pRoom);
  if (vRoom == null) {
    return pPlan;
  }

  return pPlan.copyWith(
    rooms: [
      for (final vOther in pPlan.rooms)
        vOther.name == vRoom.name
            ? vOther.copyWith(
                scenes: [
                  for (final vScene in vOther.scenes)
                    if (vScene.name != pName) vScene,
                ],
              )
            : vOther,
    ],
  );
}

/// Renomme une pièce. Les appareils n'ont pas à suivre : ils sont reliés par leur place.
(HousePlan, PlanProblem?) renameRoomIn(HousePlan pPlan, String pFrom, String pTo) {
  if (pPlan.roomNamed(pFrom) == null) {
    return (pPlan, PlanProblem.unknownRoom);
  }
  final vProblem = roomNameProblem(pPlan, pTo, except: pFrom);
  if (vProblem != null) {
    return (pPlan, vProblem);
  }

  return (
    pPlan.copyWith(
      rooms: [
        for (final vRoom in pPlan.rooms)
          vRoom.name == pFrom ? vRoom.copyWith(name: pTo.trim()) : vRoom,
      ],
    ),
    null,
  );
}

/// Supprime une pièce, les appareils et les éléments posés dedans.
HousePlan removeRoomFrom(HousePlan pPlan, String pName) {
  final vRoom = pPlan.roomNamed(pName);
  if (vRoom == null) {
    return pPlan;
  }
  final vInside = pPlan.devicesIn(pName);
  final vItems = pPlan.itemsIn(pName);

  return pPlan.copyWith(
    rooms: [
      for (final vOther in pPlan.rooms)
        if (vOther.name != pName) vOther,
    ],
    devices: [
      for (final vDevice in pPlan.devices)
        if (!vInside.contains(vDevice)) vDevice,
    ],
    items: [
      for (final vItem in pPlan.items)
        if (!vItems.contains(vItem)) vItem,
    ],
  );
}

/// Déplacement ramené à la grille, puis collé aux bords des voisines de l'étage quand ils sont à
/// moins de [planSnapDistance]. Renvoie le déplacement à appliquer.
({int dx, int dy}) snapMove(HousePlan pPlan, String pRoom, int pDx, int pDy) {
  final vRoom = pPlan.roomNamed(pRoom);
  if (vRoom == null) {
    return (dx: pDx, dy: pDy);
  }
  var vDx = snapToGrid(vRoom.left + pDx) - vRoom.left;
  var vDy = snapToGrid(vRoom.top + pDy) - vRoom.top;
  var vBestX = planSnapDistance;
  var vBestY = planSnapDistance;
  for (final vOther in pPlan.roomsOn(vRoom.floor)) {
    if (vOther.name == pRoom) {
      continue;
    }
    // Bords gauche et droit de la pièce déplacée contre ceux de la voisine
    for (final vDelta in [
      vOther.right - (vRoom.left + vDx),
      vOther.left - (vRoom.right + vDx),
      vOther.left - (vRoom.left + vDx),
      vOther.right - (vRoom.right + vDx),
    ]) {
      if (vDelta.abs() < vBestX) {
        vBestX = vDelta.abs();
        vDx += vDelta;
      }
    }
    for (final vDelta in [
      vOther.bottom - (vRoom.top + vDy),
      vOther.top - (vRoom.bottom + vDy),
      vOther.top - (vRoom.top + vDy),
      vOther.bottom - (vRoom.bottom + vDy),
    ]) {
      if (vDelta.abs() < vBestY) {
        vBestY = vDelta.abs();
        vDy += vDelta;
      }
    }
  }

  return (dx: vDx, dy: vDy);
}

/// Déplace une pièce avec ses appareils et ses éléments. Refusé si elle chevaucherait une voisine.
(HousePlan, PlanProblem?) moveRoomIn(HousePlan pPlan, String pName, int pDx, int pDy) {
  final vRoom = pPlan.roomNamed(pName);
  if (vRoom == null) {
    return (pPlan, PlanProblem.unknownRoom);
  }
  final vZones = [for (final vZone in vRoom.zones) vZone.moved(pDx, pDy)];
  if (!isFree(pPlan, vRoom.floor, vZones, except: pName)) {
    return (pPlan, PlanProblem.overlap);
  }
  final vInside = pPlan.devicesIn(pName);
  final vItems = pPlan.itemsIn(pName);

  return (
    pPlan.copyWith(
      rooms: [
        for (final vOther in pPlan.rooms)
          vOther.name == pName ? vOther.copyWith(zones: vZones) : vOther,
      ],
      devices: [
        for (final vDevice in pPlan.devices)
          vInside.contains(vDevice) ? vDevice.moved(pDx, pDy) : vDevice,
      ],
      items: [
        for (final vItem in pPlan.items) vItems.contains(vItem) ? vItem.moved(pDx, pDy) : vItem,
      ],
    ),
    null,
  );
}

/// Nouvelle taille d'une zone de la pièce ; les appareils qui tomberaient dehors sont ramenés dans
/// la pièce.
(HousePlan, PlanProblem?) resizeZoneIn(
  HousePlan pPlan,
  String pName,
  int pIndex,
  int pWidth,
  int pDepth,
) {
  final vRoom = pPlan.roomNamed(pName);
  if (vRoom == null || pIndex < 0 || pIndex >= vRoom.zones.length) {
    return (pPlan, PlanProblem.unknownRoom);
  }
  if (!validSide(pWidth) || !validSide(pDepth)) {
    return (pPlan, PlanProblem.badSize);
  }
  final vZones = [...vRoom.zones];
  vZones[pIndex] = vZones[pIndex].copyWith(width: pWidth, depth: pDepth);
  if (!isFree(pPlan, vRoom.floor, vZones, except: pName)) {
    return (pPlan, PlanProblem.overlap);
  }
  final vNext = pPlan.copyWith(
    rooms: [
      for (final vOther in pPlan.rooms)
        vOther.name == pName ? vOther.copyWith(zones: vZones) : vOther,
    ],
  );

  return (_pullInside(pPlan, vNext, pName), null);
}

/// Ramène dans la pièce les appareils qui y étaient avant [pBefore] et n'y sont plus dans [pAfter].
HousePlan _pullInside(HousePlan pBefore, HousePlan pAfter, String pName) {
  final vWere = pBefore.devicesIn(pName);
  final vRoom = pAfter.roomNamed(pName)!;

  return pAfter.copyWith(
    devices: [
      for (final vDevice in pAfter.devices)
        if (vWere.contains(vDevice) && !vRoom.contains(vDevice.x, vDevice.y))
          _inside(vRoom, vDevice)
        else
          vDevice,
    ],
  );
}

PlacedDevice _inside(PlanRoom pRoom, PlacedDevice pDevice) {
  final vZone = pRoom.zones.first;

  return pDevice.at(
    pDevice.x.clamp(vZone.x, vZone.right - 1),
    pDevice.y.clamp(vZone.y, vZone.bottom - 1),
  );
}

/// Ajoute une zone à la pièce, collée à droite de sa dernière zone ; chevauchement et dimensions
/// sont contrôlés.
(HousePlan, PlanProblem?) addZoneTo(
  HousePlan pPlan,
  String pName, {
  required String zoneName,
  required int width,
  required int depth,
}) {
  final vRoom = pPlan.roomNamed(pName);
  if (vRoom == null) {
    return (pPlan, PlanProblem.unknownRoom);
  }
  if (!validSide(width) || !validSide(depth)) {
    return (pPlan, PlanProblem.badSize);
  }
  PlanZone? vFound;
  for (final vBase in vRoom.zones.reversed) {
    final vCandidates = [
      PlanZone(x: vBase.right, y: vBase.y, width: width, depth: depth, name: zoneName.trim()),
      PlanZone(x: vBase.x, y: vBase.bottom, width: width, depth: depth, name: zoneName.trim()),
      PlanZone(x: vBase.x - width, y: vBase.y, width: width, depth: depth, name: zoneName.trim()),
      PlanZone(x: vBase.x, y: vBase.y - depth, width: width, depth: depth, name: zoneName.trim()),
    ];
    for (final vCandidate in vCandidates) {
      if (vCandidate.x >= 0 &&
          vCandidate.y >= 0 &&
          isFree(pPlan, vRoom.floor, [...vRoom.zones, vCandidate], except: pName) &&
          vRoom.zones.every((pZone) => !pZone.overlaps(vCandidate))) {
        vFound = vCandidate;
        break;
      }
    }
    if (vFound != null) {
      break;
    }
  }
  if (vFound == null) {
    return (pPlan, PlanProblem.overlap);
  }

  return (
    pPlan.copyWith(
      rooms: [
        for (final vOther in pPlan.rooms)
          vOther.name == pName ? vOther.copyWith(zones: [...vOther.zones, vFound]) : vOther,
      ],
    ),
    null,
  );
}

/// Retire une zone ; la dernière zone d'une pièce ne peut pas partir (il faut supprimer la pièce).
(HousePlan, PlanProblem?) removeZoneFrom(HousePlan pPlan, String pName, int pIndex) {
  final vRoom = pPlan.roomNamed(pName);
  if (vRoom == null || pIndex < 0 || pIndex >= vRoom.zones.length || vRoom.zones.length < 2) {
    return (pPlan, PlanProblem.unknownRoom);
  }
  final vZones = [
    for (var vAt = 0; vAt < vRoom.zones.length; vAt++)
      if (vAt != pIndex) vRoom.zones[vAt],
  ];
  final vNext = pPlan.copyWith(
    rooms: [
      for (final vOther in pPlan.rooms)
        vOther.name == pName ? vOther.copyWith(zones: vZones) : vOther,
    ],
  );

  return (_pullInside(pPlan, vNext, pName), null);
}

/// Renomme une zone.
HousePlan renameZoneIn(HousePlan pPlan, String pName, int pIndex, String pZoneName) {
  final vRoom = pPlan.roomNamed(pName);
  if (vRoom == null || pIndex < 0 || pIndex >= vRoom.zones.length) {
    return pPlan;
  }
  final vZones = [...vRoom.zones];
  vZones[pIndex] = vZones[pIndex].copyWith(name: pZoneName.trim());

  return pPlan.copyWith(
    rooms: [
      for (final vOther in pPlan.rooms)
        vOther.name == pName ? vOther.copyWith(zones: vZones) : vOther,
    ],
  );
}

/// Pose un appareil au point donné, ramené à la grille. Il doit tomber dans une pièce de l'étage ;
/// un appareil déjà posé est déplacé, jamais dupliqué.
(HousePlan, PlanProblem?) placeDeviceOn(
  HousePlan pPlan,
  PlanDeviceKind pKind,
  String pRef, {
  required int floor,
  required int x,
  required int y,
}) {
  final vX = snapToGrid(x);
  final vY = snapToGrid(y);
  if (pPlan.roomAt(floor, vX, vY) == null) {
    return (pPlan, PlanProblem.outsideRoom);
  }
  final vDevice = PlacedDevice(kind: pKind, ref: pRef, floor: floor, x: vX, y: vY);

  return (
    pPlan.copyWith(
      devices: [
        for (final vOther in pPlan.devices)
          if (!vOther.isSame(pKind, pRef)) vOther,
        vDevice,
      ],
    ),
    null,
  );
}

HousePlan removeDeviceFrom(HousePlan pPlan, PlanDeviceKind pKind, String pRef) => pPlan.copyWith(
  devices: [
    for (final vDevice in pPlan.devices)
      if (!vDevice.isSame(pKind, pRef)) vDevice,
  ],
);

/// Premier point libre au centre d'une pièce, décalé selon le nombre d'appareils déjà là, pour que
/// des appareils posés d'un coup ne se superposent pas.
({int x, int y}) devicePoint(HousePlan pPlan, PlanRoom pRoom) {
  final vZone = pRoom.zones.first;
  final vCount = pPlan.devicesIn(pRoom.name).length;
  final vX = vZone.x + vZone.width ~/ 2 + (vCount % 4 - 1) * 500;
  final vY = vZone.y + vZone.depth ~/ 2 + (vCount ~/ 4) * 500;

  return (
    x: snapToGrid(vX.clamp(vZone.x, vZone.right - 1)),
    y: snapToGrid(vY.clamp(vZone.y, vZone.bottom - 1)),
  );
}

/// Plan de départ tiré des pièces déjà saisies : une pièce par nom d'emplacement, carrée d'après sa
/// surface (12 m² quand elle n'est pas dite), rangée de gauche à droite par étage. Les capteurs sont
/// posés dans leur pièce. Les capteurs du dehors et ceux sans pièce ne sont pas repris.
HousePlan planFromHouse(House pHouse) {
  var rPlan = const HousePlan();
  final vRooms = <(String, int), double?>{};
  for (final vPlace in pHouse.places.values) {
    final vName = vPlace.room.trim();
    final vFloor = vPlace.floor;
    if (vPlace.outdoor || vName.isEmpty || vFloor == null) {
      continue;
    }
    final vKey = (vName, vFloor);
    vRooms[vKey] = vRooms[vKey] ?? vPlace.area;
  }
  final vSorted = vRooms.entries.toList()
    ..sort((pA, pB) {
      final vByFloor = pA.key.$2.compareTo(pB.key.$2);

      return vByFloor != 0 ? vByFloor : pA.key.$1.compareTo(pB.key.$1);
    });
  final vCursor = <int, ({int x, int y, int rowHeight})>{};
  for (final vEntry in vSorted) {
    final vFloor = vEntry.key.$2;
    final vSide = max(
      planMinSide,
      min(planMaxSide, snapToGrid((sqrt((vEntry.value ?? _migrationArea) * 1e6)).round())),
    );
    var vAt = vCursor[vFloor] ?? (x: 0, y: 0, rowHeight: 0);
    if (vAt.x > 0 && vAt.x + vSide > _migrationRow) {
      vAt = (x: 0, y: vAt.y + vAt.rowHeight + _migrationGap, rowHeight: 0);
    }
    final vRoom = PlanRoom(
      name: vEntry.key.$1,
      floor: vFloor,
      zones: [PlanZone(x: vAt.x, y: vAt.y, width: vSide, depth: vSide)],
    );
    rPlan = rPlan.copyWith(rooms: [...rPlan.rooms, vRoom]);
    vCursor[vFloor] = (
      x: vAt.x + vSide + _migrationGap,
      y: vAt.y,
      rowHeight: max(vAt.rowHeight, vSide),
    );
  }
  for (final vEntry in pHouse.places.entries) {
    final vRoom = rPlan.roomNamed(vEntry.value.room.trim());
    if (vRoom == null || vEntry.value.outdoor || vEntry.value.floor != vRoom.floor) {
      continue;
    }
    final vSpot = devicePoint(rPlan, vRoom);
    rPlan = placeDeviceOn(
      rPlan,
      PlanDeviceKind.sensor,
      vEntry.key,
      floor: vRoom.floor,
      x: vSpot.x,
      y: vSpot.y,
    ).$1;
  }

  return rPlan;
}

Map<String, Object?> _zoneJson(PlanZone pZone) => {
  'x': pZone.x,
  'y': pZone.y,
  'width': pZone.width,
  'depth': pZone.depth,
  if (pZone.name.isNotEmpty) 'name': pZone.name,
};

/// Contenu de `plan-maison.json`.
String housePlanJson(HousePlan pPlan) => const JsonEncoder.withIndent('  ').convert({
  'version': planFileVersion,
  'rooms': [
    for (final vRoom in pPlan.rooms)
      {
        'name': vRoom.name,
        'floor': vRoom.floor,
        'zones': [for (final vZone in vRoom.zones) _zoneJson(vZone)],
        if (vRoom.scenes.isNotEmpty) 'scenes': scenesJson(vRoom.scenes),
        if (vRoom.ceiling != null) 'ceiling': ceilingJson(vRoom.ceiling!),
      },
  ],
  'devices': [
    for (final vDevice in pPlan.devices)
      {
        'kind': vDevice.kind.name,
        'ref': vDevice.ref,
        'floor': vDevice.floor,
        'x': vDevice.x,
        'y': vDevice.y,
      },
  ],
  if (pPlan.items.isNotEmpty) 'items': [for (final vItem in pPlan.items) itemJson(vItem)],
  if (pPlan.backdrop != null) 'backdrop': backdropJson(pPlan.backdrop!),
});

/// Relit le fichier. Un fichier abîmé donne un plan vide ; une pièce sans nom, sans zone valide ou
/// en double est ignorée, de même qu'un appareil inconnu ou posé hors de toute pièce.
HousePlan parseHousePlan(String pText) {
  final Object? vRoot;
  try {
    vRoot = jsonDecode(pText);
  } on FormatException {
    return const HousePlan();
  }
  if (vRoot is! Map<String, dynamic>) {
    return const HousePlan();
  }
  var rPlan = const HousePlan();
  final vRawRooms = vRoot['rooms'];
  if (vRawRooms is List) {
    for (final vRaw in vRawRooms) {
      if (vRaw is! Map<String, dynamic>) {
        continue;
      }
      final vName = vRaw['name'];
      final vFloor = vRaw['floor'];
      final vRawZones = vRaw['zones'];
      if (vName is! String ||
          vName.trim().isEmpty ||
          vFloor is! int ||
          vRawZones is! List ||
          rPlan.roomNamed(vName.trim()) != null) {
        continue;
      }
      final vZones = <PlanZone>[];
      for (final vRawZone in vRawZones) {
        if (vRawZone is! Map<String, dynamic>) {
          continue;
        }
        final vX = vRawZone['x'];
        final vY = vRawZone['y'];
        final vWidth = vRawZone['width'];
        final vDepth = vRawZone['depth'];
        if (vX is int &&
            vY is int &&
            vWidth is int &&
            vDepth is int &&
            validSide(vWidth) &&
            validSide(vDepth)) {
          vZones.add(
            PlanZone(
              x: vX,
              y: vY,
              width: vWidth,
              depth: vDepth,
              name: vRawZone['name'] is String ? vRawZone['name'] as String : '',
            ),
          );
        }
      }
      if (vZones.isNotEmpty) {
        rPlan = rPlan.copyWith(
          rooms: [
            ...rPlan.rooms,
            PlanRoom(
              name: vName.trim(),
              floor: vFloor,
              zones: vZones,
              scenes: parseScenes(vRaw['scenes']),
              ceiling: ceilingFromJson(vRaw['ceiling']),
            ),
          ],
        );
      }
    }
  }
  final vRawDevices = vRoot['devices'];
  if (vRawDevices is List) {
    for (final vRaw in vRawDevices) {
      if (vRaw is! Map<String, dynamic>) {
        continue;
      }
      final vKind = PlanDeviceKind.values.where((pKind) => pKind.name == vRaw['kind']).firstOrNull;
      final vRef = vRaw['ref'];
      final vFloor = vRaw['floor'];
      final vX = vRaw['x'];
      final vY = vRaw['y'];
      if (vKind == null || vRef is! String || vFloor is! int || vX is! int || vY is! int) {
        continue;
      }
      if (rPlan.roomAt(vFloor, vX, vY) == null) {
        continue;
      }
      rPlan = rPlan.copyWith(
        devices: [
          for (final vOther in rPlan.devices)
            if (!vOther.isSame(vKind, vRef)) vOther,
          PlacedDevice(kind: vKind, ref: vRef, floor: vFloor, x: vX, y: vY),
        ],
      );
    }
  }

  return rPlan.copyWith(
    items: parseItems(vRoot['items']),
    backdrop: parseBackdrop(vRoot['backdrop']),
  );
}
