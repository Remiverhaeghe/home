/// Plan schématique d'un étage : une case par pièce, de taille proportionnelle à sa surface et
/// colorée par sa température. Ce n'est pas un plan à l'échelle : la place des pièces les unes
/// par rapport aux autres n'est pas connue, seules leurs tailles relatives le sont.
library;

import 'dart:math' show sqrt;

import 'house.dart';
import 'reading.dart';
import 'rooms.dart';

/// Surface prise pour une case quand la pièce n'a pas de surface saisie, en m².
const defaultBlockArea = 12.0;

class FloorBlock {
  const FloorBlock({required this.room, required this.temp, required this.humidity, this.area});

  final String room;
  final double temp;
  final double humidity;

  /// Surface saisie en m², null quand elle n'est pas dite.
  final double? area;

  /// Côté de la case en mètres : racine de la surface, de quoi garder les proportions d'un carré.
  double get side => sqrt(area ?? defaultBlockArea);
}

class FloorSchematic {
  const FloorSchematic({required this.floor, required this.blocks});

  /// Niveau, null pour les pièces dont l'étage n'est pas dit.
  final int? floor;

  /// Par ordre alphabétique.
  final List<FloorBlock> blocks;

  /// Surface connue de l'étage en m².
  double get knownArea => blocks.fold(0.0, (pSum, pBlock) => pSum + (pBlock.area ?? 0));
}

/// Les étages du haut vers le bas, puis les pièces sans étage.
List<FloorSchematic> floorSchematics(List<Sensor> pSensors, House pHouse) {
  final vByFloor = <int?, List<FloorBlock>>{};
  for (final vRoom in roomStatuses(pSensors, pHouse)) {
    double? vArea;
    for (final vName in vRoom.sensors) {
      vArea ??= pHouse.placeOf(vName).area;
    }
    vByFloor
        .putIfAbsent(vRoom.floor, () => [])
        .add(
          FloorBlock(room: vRoom.room, temp: vRoom.temp, humidity: vRoom.humidity, area: vArea),
        );
  }
  final vFloors = vByFloor.keys.toList()..sort((pA, pB) => (pB ?? -99).compareTo(pA ?? -99));

  return [
    for (final vFloor in vFloors)
      FloorSchematic(
        floor: vFloor,
        blocks: vByFloor[vFloor]!..sort((pA, pB) => pA.room.compareTo(pB.room)),
      ),
  ];
}
