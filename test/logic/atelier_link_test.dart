import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/atelier_link.dart';
import 'package:home/logic/house.dart';

void main() {
  const vHouse = House(
    places: {
      'a': SensorPlace(room: 'Salon', floor: 0, area: 25.5, ceiling: 2.5),
      'b': SensorPlace(room: 'salon', floor: 0),
      'c': SensorPlace(room: 'Chambre', floor: 1, ceiling: 2.4),
      'd': SensorPlace(room: 'Cave', area: 10, floor: 0),
      'e': SensorPlace(room: 'Garage', floor: 0),
      'f': SensorPlace(room: 'Jardin', outdoor: true, area: 100),
    },
  );

  test('les dimensions sortent en millimètres entiers', () {
    final vRooms = atelierRooms(vHouse);

    expect(vRooms.map((pRoom) => pRoom.name), ['Cave', 'Chambre', 'Salon']);
    final vSalon = vRooms.last;
    expect(vSalon.areaMm2, 25500000);
    expect(vSalon.ceilingMm, 2500);
    expect(vSalon.floor, 0);
    expect(vRooms[1].areaMm2, isNull);
    expect(vRooms[1].ceilingMm, 2400);
  });

  test('une pièce sans dimension et le dehors ne sont pas envoyés', () {
    final vNames = atelierRooms(vHouse).map((pRoom) => pRoom.name);

    expect(vNames, isNot(contains('Garage')));
    expect(vNames, isNot(contains('Jardin')));
  });

  test('le fichier est un JSON versionné qui nomme sa source', () {
    final vJson = jsonDecode(atelierRoomsJson(vHouse)) as Map<String, dynamic>;
    final vFirst = (vJson['pieces'] as List<dynamic>).first as Map<String, dynamic>;

    expect(vJson['version'], 1);
    expect(vJson['source'], 'home');
    expect(vFirst, {'nom': 'Cave', 'niveau': 0, 'surface_mm2': 10000000});
  });

  test('une maison vide donne une liste vide', () {
    expect((jsonDecode(atelierRoomsJson(const House())) as Map)['pieces'], isEmpty);
  });
}
