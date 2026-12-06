import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/house_plan.dart';
import 'package:home/logic/plan_widget.dart';
import 'package:home/logic/rooms.dart';
import 'package:home/ui/plan_heat.dart';

void main() {
  final vNow = DateTime(2026, 12, 7, 8, 30);

  RoomStatus status(String pName, double pTemp, [int pFloor = 0]) => RoomStatus(
    room: pName,
    floor: pFloor,
    sensors: const ['a'],
    temp: pTemp,
    humidity: 50,
    range: const HumidityRange(40, 60),
  );

  PlanRoom room(String pName, int pFloor, int pX) => PlanRoom(
    name: pName,
    floor: pFloor,
    zones: [PlanZone(x: pX, y: 0, width: 3000, depth: 4000)],
  );

  test('les couleurs sont celles du plan de l\'appli', () {
    for (final vTemp in [10.0, 14.0, 17.3, 21.0, 25.5, 28.0, 33.0]) {
      expect(planWidgetColor(vTemp), planHeatColor(vTemp).toARGB32(), reason: '$vTemp °C');
    }
    expect(planWidgetMin, planHeatMin);
    expect(planWidgetMax, planHeatMax);
  });

  test('le widget montre l\'étage qui a le plus de pièces relevées', () {
    final vPlan = HousePlan(
      rooms: [room('Salon', 0, 0), room('Chambre', 1, 0), room('Bureau', 1, 3000)],
    );

    expect(
      planWidgetFloor(vPlan, [status('Salon', 20), status('Chambre', 18), status('Bureau', 19)]),
      1,
    );
    expect(planWidgetFloor(vPlan, [status('Salon', 20), status('Chambre', 18)]), 0);
  });

  test('sans pièce relevée sur le plan, il n\'y a rien à montrer', () {
    final vPlan = HousePlan(rooms: [room('Salon', 0, 0)]);

    expect(planWidgetFloor(vPlan, [status('Cave', 12)]), isNull);
    expect(planWidgetJson(vPlan, [status('Cave', 12)], vNow), isNull);
    expect(planWidgetJson(const HousePlan(), [status('Salon', 20)], vNow), isNull);
  });

  test('le fichier donne chaque étage relevé, avec zones, température et couleur', () {
    final vPlan = HousePlan(
      rooms: [
        room('Salon', 0, 0),
        room('Cuisine', 0, 3000),
        room('Chambre', 1, 0),
        room('Grenier', 2, 0),
      ],
    );

    final vJson =
        jsonDecode(planWidgetJson(vPlan, [status('Salon', 21.46), status('Chambre', 17)], vNow)!)
            as Map;
    final vFloors = vJson['etages'] as List;
    final vGround = (vFloors[0] as Map)['pieces'] as List;

    expect(vJson['at'], vNow.toIso8601String());
    expect(vJson['defaut'], 0);
    expect(vFloors.map((pFloor) => (pFloor as Map)['etage']), [0, 1]);
    expect(vGround.map((pRoom) => (pRoom as Map)['nom']), ['Salon', 'Cuisine']);
    expect((vGround[0] as Map)['temp'], 21.5);
    expect((vGround[0] as Map)['couleur'], planWidgetColor(21.46));
    expect((vGround[0] as Map)['zones'], [
      [0, 0, 3000, 4000],
    ]);
  });

  test('l\'étage par défaut est repéré dans la liste des étages', () {
    final vPlan = HousePlan(
      rooms: [room('Salon', 0, 0), room('Chambre', 1, 0), room('Bureau', 1, 3000)],
    );

    final vJson =
        jsonDecode(
              planWidgetJson(vPlan, [
                status('Salon', 20),
                status('Chambre', 18),
                status('Bureau', 19),
              ], vNow)!,
            )
            as Map;

    expect(vJson['defaut'], 1);
  });

  test('une pièce sans relevé est grise et sans température', () {
    final vPlan = HousePlan(rooms: [room('Salon', 0, 0), room('Cuisine', 0, 3000)]);

    final vJson = jsonDecode(planWidgetJson(vPlan, [status('Salon', 20)], vNow)!) as Map;
    final vKitchen = (((vJson['etages'] as List)[0] as Map)['pieces'] as List)[1] as Map;

    expect(vKitchen['temp'], isNull);
    expect(vKitchen['couleur'], planWidgetNoReading);
  });
}
