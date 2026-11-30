import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/floor_schematic.dart';
import 'package:home/logic/house.dart';
import 'package:home/logic/reading.dart';

void main() {
  Sensor sensor(String pName, double pTemp) => Sensor(
    name: pName,
    readings: [Reading(at: DateTime(2026, 11, 29, 8), temp: pTemp, humidity: 50)],
  );

  test('les étages vont du haut vers le bas, les pièces sans étage en dernier', () {
    final vSchematics = floorSchematics(
      [sensor('a', 20), sensor('b', 17), sensor('c', 19), sensor('d', 18)],
      const House(
        places: {
          'a': SensorPlace(room: 'Salon', floor: 0, area: 25),
          'b': SensorPlace(room: 'Chambre', floor: 1, area: 16),
          'c': SensorPlace(room: 'Bureau', floor: 1),
          'd': SensorPlace(room: 'Cave'),
        },
      ),
    );

    expect(vSchematics.map((pFloor) => pFloor.floor), [1, 0, null]);
    expect(vSchematics.first.blocks.map((pBlock) => pBlock.room), ['Bureau', 'Chambre']);
  });

  test('le côté d\'une case suit la surface, avec une surface par défaut', () {
    final vSchematics = floorSchematics(
      [sensor('a', 20), sensor('b', 17)],
      const House(
        places: {
          'a': SensorPlace(room: 'Salon', floor: 0, area: 25),
          'b': SensorPlace(room: 'Bureau', floor: 0),
        },
      ),
    );
    final vBlocks = {for (final vBlock in vSchematics.single.blocks) vBlock.room: vBlock};

    expect(vBlocks['Salon']!.side, closeTo(5, 1e-9));
    expect(vBlocks['Bureau']!.area, isNull);
    expect(vBlocks['Bureau']!.side, closeTo(3.4641, 1e-3));
    expect(vSchematics.single.knownArea, 25);
  });

  test('sans capteur rangé, il n\'y a rien à dessiner', () {
    expect(floorSchematics([sensor('a', 20)], const House()), isEmpty);
  });
}
