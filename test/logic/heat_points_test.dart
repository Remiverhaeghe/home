import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/heat_points.dart';
import 'package:home/logic/house.dart';
import 'package:home/logic/house_plan.dart';
import 'package:home/logic/reading.dart';

void main() {
  final vNow = DateTime(2026, 12, 5, 18);
  Sensor sensor(String pName, double pTemp) => Sensor(
    name: pName,
    readings: [Reading(at: vNow, temp: pTemp, humidity: 50)],
  );

  const vHouse = House(
    places: {
      'a': SensorPlace(room: 'Salon', floor: 0),
      'b': SensorPlace(room: 'Chambre', floor: 0),
    },
  );
  const vPlan = HousePlan(
    rooms: [
      PlanRoom(name: 'Salon', floor: 0, zones: [PlanZone(x: 0, y: 0, width: 4000, depth: 4000)]),
      PlanRoom(
        name: 'Chambre',
        floor: 0,
        zones: [PlanZone(x: 4000, y: 0, width: 4000, depth: 2000)],
      ),
      PlanRoom(name: 'Étage', floor: 1, zones: [PlanZone(x: 0, y: 0, width: 4000, depth: 4000)]),
    ],
    devices: [
      PlacedDevice(kind: PlanDeviceKind.sensor, ref: 'a', floor: 0, x: 1000, y: 1000),
      PlacedDevice(kind: PlanDeviceKind.clim, ref: 'x', floor: 0, x: 1500, y: 1500),
      PlacedDevice(kind: PlanDeviceKind.sensor, ref: 'muet', floor: 0, x: 2000, y: 2000),
      PlacedDevice(kind: PlanDeviceKind.sensor, ref: 'a', floor: 0, x: 9000, y: 9000),
      PlacedDevice(kind: PlanDeviceKind.sensor, ref: 'a', floor: 1, x: 500, y: 500),
    ],
  );

  test('un capteur posé donne un point à sa place, dans sa pièce', () {
    final vResult = heatPointsOf(
      plan: vPlan,
      floor: 0,
      sensors: [sensor('a', 21), sensor('b', 17)],
      house: vHouse,
    );

    expect(vResult.placed, 1);
    final vPlaced = vResult.points.first;
    expect((vPlaced.x, vPlaced.y, vPlaced.temp, vPlaced.room), (1000, 1000, 21.0, 'Salon'));
  });

  test('une pièce sans capteur posé mais avec une température reçoit un point central', () {
    final vResult = heatPointsOf(
      plan: vPlan,
      floor: 0,
      sensors: [sensor('a', 21), sensor('b', 17)],
      house: vHouse,
    );

    expect(vResult.points, hasLength(2));
    final vCentral = vResult.points.last;
    expect((vCentral.x, vCentral.y, vCentral.temp, vCentral.room), (6000, 1000, 17.0, 'Chambre'));
  });

  test('un capteur muet, un appareil d\'un autre type ou hors pièce ne donnent aucun point', () {
    final vResult = heatPointsOf(plan: vPlan, floor: 0, sensors: [sensor('a', 21)], house: vHouse);

    expect(vResult.placed, 1);
    expect(vResult.points, hasLength(1));
  });

  test('chaque étage ne compte que ses propres capteurs', () {
    final vResult = heatPointsOf(plan: vPlan, floor: 1, sensors: [sensor('a', 21)], house: vHouse);

    expect(vResult.placed, 1);
    expect(vResult.points.single.room, 'Étage');
  });

  test('sans capteur ni température, rien', () {
    final vResult = heatPointsOf(plan: vPlan, floor: 0, sensors: const [], house: vHouse);

    expect(vResult.points, isEmpty);
    expect(vResult.placed, 0);
  });
}
