import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/house.dart';
import 'package:home/logic/place_sorting.dart';

void main() {
  const vHouse = House(
    places: {
      'salon': SensorPlace(room: 'Salon'),
      'jardin': SensorPlace(outdoor: true),
      'cave': SensorPlace(frostAt: 2),
    },
  );

  test('seuls les capteurs sans pièce et pas dehors sont à ranger, dans l\'ordre', () {
    expect(sensorsToSort(['salon', 'cave', 'jardin', 'neuf'], vHouse), ['cave', 'neuf']);
    expect(sensorsToSort(const [], vHouse), isEmpty);
  });

  test('ranger dans une pièce garde le reste et prend le niveau dit', () {
    const vCurrent = SensorPlace(floor: 1, area: 12, ceiling: 2.5, offset: -0.5, frostAt: 2);
    final vSame = placedIn(vCurrent, ' Cave ');
    final vOther = placedIn(vCurrent, 'Cave', pFloor: -1);

    expect(vSame.room, 'Cave');
    expect(vSame.floor, 1);
    expect(vSame.area, 12);
    expect(vSame.offset, -0.5);
    expect(vOther.floor, -1);
    expect(vOther.frostAt, 2);
  });

  test('marquer dehors garde le décalage et les seuils, pas la pièce', () {
    final vOut = placedOutdoors(const SensorPlace(room: 'Salon', floor: 0, offset: 1, frostAt: 3));

    expect(vOut.outdoor, isTrue);
    expect(vOut.room, '');
    expect(vOut.floor, isNull);
    expect(vOut.offset, 1);
    expect(vOut.frostAt, 3);
  });
}
