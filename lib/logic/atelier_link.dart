/// Dimensions des pièces au format qu'Atelier peut lire : longueurs en millimètres entiers, surfaces
/// en millimètres carrés. Home n'envoie rien : le fichier est rangé sur demande, et c'est
/// à l'autre appli de venir le lire (voir `docs/echange-pieces.md`).
library;

import 'dart:convert';

import 'house.dart';

class AtelierRoom {
  const AtelierRoom({required this.name, this.floor, this.areaMm2, this.ceilingMm});

  final String name;
  final int? floor;

  /// Surface au sol en mm², null quand elle n'est pas dite.
  final int? areaMm2;

  /// Hauteur sous plafond en mm, null quand elle n'est pas dite.
  final int? ceilingMm;
}

/// Pièces de la maison ayant au moins une surface ou une hauteur, par ordre alphabétique. Un
/// capteur qui donne la surface ou la hauteur suffit : le premier renseigné l'emporte.
List<AtelierRoom> atelierRooms(House pHouse) {
  final vByRoom = <String, List<SensorPlace>>{};
  for (final vPlace in pHouse.places.values) {
    final vRoom = vPlace.room.trim();
    if (vPlace.outdoor || vRoom.isEmpty) {
      continue;
    }
    vByRoom.putIfAbsent(vRoom.toLowerCase(), () => []).add(vPlace);
  }
  final rRooms = <AtelierRoom>[];
  for (final vPlaces in vByRoom.values) {
    final vArea = vPlaces.map((pPlace) => pPlace.area).nonNulls.firstOrNull;
    final vCeiling = vPlaces.map((pPlace) => pPlace.ceiling).nonNulls.firstOrNull;
    if (vArea == null && vCeiling == null) {
      continue;
    }
    final vFloors = {for (final vPlace in vPlaces) ?vPlace.floor};
    rRooms.add(
      AtelierRoom(
        name: vPlaces.first.room.trim(),
        floor: vFloors.length == 1 ? vFloors.first : null,
        areaMm2: vArea == null ? null : (vArea * 1000000).round(),
        ceilingMm: vCeiling == null ? null : (vCeiling * 1000).round(),
      ),
    );
  }
  rRooms.sort((pA, pB) => pA.name.toLowerCase().compareTo(pB.name.toLowerCase()));

  return rRooms;
}

/// Fichier `home-pieces.json`, version 1.
String atelierRoomsJson(House pHouse) => jsonEncode({
  'version': 1,
  'source': 'home',
  'pieces': [
    for (final vRoom in atelierRooms(pHouse))
      {
        'nom': vRoom.name,
        if (vRoom.floor != null) 'niveau': vRoom.floor,
        if (vRoom.areaMm2 != null) 'surface_mm2': vRoom.areaMm2,
        if (vRoom.ceilingMm != null) 'hauteur_mm': vRoom.ceilingMm,
      },
  ],
});
