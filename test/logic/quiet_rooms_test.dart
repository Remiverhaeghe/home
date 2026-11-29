import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/house.dart';
import 'package:home/logic/quiet_rooms.dart';
import 'package:home/logic/reading.dart';

void main() {
  final vNow = DateTime(2026, 11, 29, 12);

  /// Un relevé toutes les 3 h pendant [pDays] jours ; la température oscille de [pSwing] °C.
  Sensor sensor(String pName, {int pDays = 6, double pSwing = 0.4, double pHumSwing = 2}) => Sensor(
    name: pName,
    readings: [
      for (var vStep = pDays * 8; vStep > 0; vStep--)
        Reading(
          at: vNow.subtract(Duration(hours: vStep * 3)),
          temp: 18 + (vStep.isEven ? pSwing : 0),
          humidity: 50 + (vStep.isEven ? pHumSwing : 0),
        ),
    ],
  );

  const vHouse = House(
    places: {
      'a': SensorPlace(room: 'Chambre d\'amis', floor: 1),
      'b': SensorPlace(room: 'Salon', floor: 0),
      'c': SensorPlace(room: 'Cave'),
      'd': SensorPlace(room: 'Jardin', outdoor: true),
    },
  );

  test('une pièce à la courbe plate est dite calme', () {
    final vQuiet = quietRooms([sensor('a')], vHouse, vNow);

    expect(vQuiet, hasLength(1));
    expect(vQuiet.single.room, 'Chambre d\'amis');
    expect(vQuiet.single.tempSwing, closeTo(0.4, 1e-9));
    expect(vQuiet.single.humiditySwing, closeTo(2, 1e-9));
    expect(vQuiet.single.days, greaterThanOrEqualTo(4));
  });

  test('une pièce qui varie dans la journée ne l\'est pas', () {
    expect(quietRooms([sensor('b', pSwing: 3)], vHouse, vNow), isEmpty);
    expect(quietRooms([sensor('b', pHumSwing: 15)], vHouse, vNow), isEmpty);
  });

  test('trop peu de journées, la pièce n\'est pas jugée', () {
    expect(quietRooms([sensor('a', pDays: 2)], vHouse, vNow), isEmpty);
  });

  test('des journées avec trop peu de relevés ne comptent pas', () {
    final vSparse = Sensor(
      name: 'a',
      readings: [
        for (var vDay = 1; vDay <= 6; vDay++)
          Reading(at: vNow.subtract(Duration(days: vDay)), temp: 18, humidity: 50),
      ],
    );

    expect(quietRooms([vSparse], vHouse, vNow), isEmpty);
  });

  test('le dehors et les capteurs sans pièce sont ignorés, le tri est alphabétique', () {
    final vQuiet = quietRooms([sensor('d'), sensor('c'), sensor('a'), sensor('zz')], vHouse, vNow);

    expect(vQuiet.map((pRoom) => pRoom.room), ['Cave', 'Chambre d\'amis']);
  });
}
