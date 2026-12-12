import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/house_plan.dart';

void main() {
  const vRoom = PlanRoom(
    name: 'Salon',
    floor: 0,
    zones: [PlanZone(x: 0, y: 0, width: 4000, depth: 3000, name: 'coin')],
  );

  test('un plan écrit se relit à l\'identique', () {
    const vPlan = HousePlan(
      rooms: [vRoom],
      devices: [PlacedDevice(kind: PlanDeviceKind.sensor, ref: 'TP357S', floor: 0, x: 100, y: 100)],
    );

    final vBack = parseHousePlan(housePlanJson(vPlan));

    expect(vBack.rooms.single.name, 'Salon');
    expect(vBack.rooms.single.zones.single.name, 'coin');
    expect(vBack.devices.single.ref, 'TP357S');
  });

  test('un fichier abîmé ou qui n\'est pas un objet donne un plan vide', () {
    expect(parseHousePlan('pas du json').rooms, isEmpty);
    expect(parseHousePlan('[1, 2]').rooms, isEmpty);
  });

  test('une pièce sans nom, en double ou sans zone valide est ignorée', () {
    const vText = '''
{"rooms": [
  {"name": " ", "floor": 0, "zones": [{"x": 0, "y": 0, "width": 4000, "depth": 3000}]},
  {"name": "Salon", "floor": 0, "zones": [{"x": 0, "y": 0, "width": 4000, "depth": 3000}]},
  {"name": "Salon", "floor": 1, "zones": [{"x": 0, "y": 0, "width": 4000, "depth": 3000}]},
  {"name": "Cave", "floor": 0, "zones": [{"x": 0, "y": 0, "width": 1, "depth": 1}]},
  {"name": "Garage", "floor": 0, "zones": "non"},
  42
]}''';

    final vPlan = parseHousePlan(vText);

    expect(vPlan.rooms.map((pRoom) => pRoom.name), ['Salon']);
  });

  test('un appareil inconnu ou posé hors de toute pièce est ignoré, un doublon remplacé', () {
    const vText = '''
{"rooms": [{"name": "Salon", "floor": 0, "zones": [{"x": 0, "y": 0, "width": 4000, "depth": 3000}]}],
 "devices": [
  {"kind": "sensor", "ref": "A", "floor": 0, "x": 10, "y": 10},
  {"kind": "sensor", "ref": "A", "floor": 0, "x": 50, "y": 50},
  {"kind": "inconnu", "ref": "B", "floor": 0, "x": 10, "y": 10},
  {"kind": "clim", "ref": "C", "floor": 0, "x": 90000, "y": 90000},
  {"kind": "clim", "ref": 3, "floor": 0, "x": 10, "y": 10}
 ]}''';

    final vPlan = parseHousePlan(vText);

    expect(vPlan.devices, hasLength(1));
    expect(vPlan.devices.single.x, 50);
  });
}
