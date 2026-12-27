import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/room_light.dart';
import 'package:home/logic/rooms.dart';

RoomStatus _room(double pTemp, double pHumidity) => RoomStatus(
  room: 'Salon',
  floor: 0,
  sensors: const ['a'],
  temp: pTemp,
  humidity: pHumidity,
  range: const HumidityRange(40, 60),
);

void main() {
  test('une pièce à 21 °C et 50 % est verte', () {
    expect(roomLight(_room(21, 50)), RoomLight.good);
  });

  test('la température un peu hors plage passe à orange, très hors plage à rouge', () {
    expect(tempLight(17), RoomLight.watch);
    expect(tempLight(25.5), RoomLight.watch);
    expect(tempLight(15), RoomLight.bad);
    expect(tempLight(27), RoomLight.bad);
    expect(tempLight(18), RoomLight.good);
    expect(tempLight(24), RoomLight.good);
  });

  test('l\'humidité hors plage compte aussi', () {
    expect(humidityLight(_room(21, 65)), RoomLight.watch);
    expect(humidityLight(_room(21, 75)), RoomLight.bad);
    expect(humidityLight(_room(21, 30)), RoomLight.watch);
    expect(humidityLight(_room(21, 25)), RoomLight.bad);
  });

  test('la pièce prend le pire des deux feux', () {
    expect(roomLight(_room(21, 75)), RoomLight.bad);
    expect(roomLight(_room(17, 50)), RoomLight.watch);
    expect(roomLight(_room(15, 75)), RoomLight.bad);
  });
}
