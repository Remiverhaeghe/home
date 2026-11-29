import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/reading.dart';
import 'package:home/logic/room_curve.dart';
import 'package:home/logic/rooms.dart';

void main() {
  final vNow = DateTime(2026, 12, 7, 18);
  const vRoom = RoomStatus(
    room: 'Salon',
    floor: 0,
    sensors: ['a', 'b'],
    temp: 20,
    humidity: 50,
    range: HumidityRange(40, 60),
  );

  Reading at(int pHoursAgo, double pTemp) => Reading(
    at: vNow.subtract(Duration(hours: pHoursAgo, minutes: 10)),
    temp: pTemp,
    humidity: 50,
  );

  test('une moyenne par heure, la plus ancienne d\'abord', () {
    final vCurve = roomCurve(
      [
        Sensor(name: 'a', readings: [at(3, 18), at(2, 19), at(1, 20), at(0, 21)]),
      ],
      vRoom,
      vNow,
    );

    expect(vCurve, [18, 19, 20, 21]);
  });

  test('les capteurs de la pièce sont moyennés, ceux d\'une autre pièce ignorés', () {
    final vCurve = roomCurve(
      [
        Sensor(name: 'a', readings: [at(2, 18), at(1, 19), at(0, 20)]),
        Sensor(name: 'b', readings: [at(2, 20), at(1, 21), at(0, 22)]),
        Sensor(name: 'cave', readings: [at(2, 5), at(1, 5), at(0, 5)]),
      ],
      vRoom,
      vNow,
    );

    expect(vCurve, [19, 20, 21]);
  });

  test('une heure sans relevé est sautée', () {
    final vCurve = roomCurve(
      [
        Sensor(name: 'a', readings: [at(5, 17), at(3, 18), at(1, 19), at(0, 20)]),
      ],
      vRoom,
      vNow,
    );

    expect(vCurve, [17, 18, 19, 20]);
  });

  test('les relevés de plus de 24 h ou du futur ne comptent pas', () {
    final vCurve = roomCurve(
      [
        Sensor(
          name: 'a',
          readings: [
            at(30, 1),
            at(2, 18),
            at(1, 19),
            at(0, 20),
            Reading(at: vNow.add(const Duration(hours: 1)), temp: 99, humidity: 50),
          ],
        ),
      ],
      vRoom,
      vNow,
    );

    expect(vCurve, [18, 19, 20]);
  });

  test('sous trois points, pas de courbe', () {
    expect(
      roomCurve(
        [
          Sensor(name: 'a', readings: [at(1, 19), at(0, 20)]),
        ],
        vRoom,
        vNow,
      ),
      isEmpty,
    );
    expect(roomCurve(const [], vRoom, vNow), isEmpty);
  });
}
