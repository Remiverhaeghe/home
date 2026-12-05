/// Scènes d'étage : quand plusieurs pièces d'un même étage ont une scène du même nom (« Nuit »),
/// un seul geste les joue toutes, chacune avec ses propres réglages. Aucun réglage de plus : c'est
/// le nom commun des scènes de pièce qui fait l'étage.
library;

import 'house_plan.dart';
import 'plan_scenes.dart';

class FloorScene {
  const FloorScene({required this.floor, required this.name, required this.rooms});

  final int floor;
  final String name;

  /// Pièces de l'étage qui ont cette scène, avec leur scène.
  final List<(String room, PlanScene scene)> rooms;
}

/// Scènes communes à au moins deux pièces d'un même étage, étage par étage puis dans l'ordre où
/// elles apparaissent. Le nom se compare sans tenir compte de la casse.
List<FloorScene> floorScenes(HousePlan pPlan) {
  final rScenes = <FloorScene>[];
  for (final vFloor in pPlan.floors) {
    final vByName = <String, List<(String, PlanScene)>>{};
    final vNames = <String, String>{};
    for (final vRoom in pPlan.roomsOn(vFloor)) {
      for (final vScene in vRoom.scenes) {
        final vKey = vScene.name.toLowerCase();
        vNames.putIfAbsent(vKey, () => vScene.name);
        vByName.putIfAbsent(vKey, () => []).add((vRoom.name, vScene));
      }
    }
    for (final vEntry in vByName.entries) {
      if (vEntry.value.length >= 2) {
        rScenes.add(FloorScene(floor: vFloor, name: vNames[vEntry.key]!, rooms: vEntry.value));
      }
    }
  }

  return rScenes;
}
