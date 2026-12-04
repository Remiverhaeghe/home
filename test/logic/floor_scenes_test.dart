import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/floor_scenes.dart';
import 'package:home/logic/house_plan.dart';
import 'package:home/logic/plan_scenes.dart';

void main() {
  const vZone = PlanZone(x: 0, y: 0, width: 3000, depth: 3000);

  PlanRoom room(String pName, int pFloor, List<PlanScene> pScenes) =>
      PlanRoom(name: pName, floor: pFloor, zones: const [vZone], scenes: pScenes);

  test('une scène du même nom dans deux pièces d\'un étage devient une scène d\'étage', () {
    final vPlan = HousePlan(
      rooms: [
        room('Salon', 0, const [PlanScene(name: 'Nuit', on: false)]),
        room('Cuisine', 0, const [PlanScene(name: 'nuit', on: false)]),
        room('Chambre', 1, const [PlanScene(name: 'Nuit', on: false)]),
      ],
    );

    final vFloors = floorScenes(vPlan);

    expect(vFloors, hasLength(1));
    expect(vFloors.single.floor, 0);
    expect(vFloors.single.name, 'Nuit');
    expect(vFloors.single.rooms.map((pEntry) => pEntry.$1), ['Salon', 'Cuisine']);
  });

  test('chaque pièce garde ses réglages, et une scène unique n\'est pas une scène d\'étage', () {
    final vPlan = HousePlan(
      rooms: [
        room('Salon', 0, const [PlanScene(name: 'Soir', on: true, setpoint: 21)]),
        room('Cuisine', 0, const [PlanScene(name: 'Soir', on: true, setpoint: 19)]),
        room('Bureau', 0, const [PlanScene(name: 'Travail', on: true, setpoint: 20)]),
      ],
    );

    final vFloors = floorScenes(vPlan);

    expect(vFloors.map((pScene) => pScene.name), ['Soir']);
    expect(vFloors.single.rooms.map((pEntry) => pEntry.$2.setpoint), [21, 19]);
  });

  test('sans plan, aucune scène d\'étage', () {
    expect(floorScenes(const HousePlan()), isEmpty);
  });
}
