import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/alerts.dart';
import 'package:home/logic/house.dart';
import 'package:home/logic/room_alerts.dart';

void main() {
  const vHouse = House(
    places: {
      'a': SensorPlace(room: 'Salon', floor: 0),
      'b': SensorPlace(room: 'Salon', floor: 0),
      'c': SensorPlace(room: 'Cave', floor: -1),
    },
  );

  test('les alertes vont dans la pièce de leur capteur, les plus graves d\'abord', () {
    final vByRoom = alertsByRoom(const [
      SensorAlert(sensorName: 'a', kind: AlertKind.airing),
      SensorAlert(sensorName: 'b', kind: AlertKind.frost, value: 2),
      SensorAlert(sensorName: 'c', kind: AlertKind.silent),
      SensorAlert(sensorName: 'inconnu', kind: AlertKind.silent),
    ], vHouse);

    expect(vByRoom.keys, unorderedEquals(['Salon', 'Cave']));
    expect(vByRoom['Salon']!.map((pAlert) => pAlert.kind), [AlertKind.frost, AlertKind.airing]);
    expect(vByRoom['Cave'], hasLength(1));
  });

  test('le niveau le plus grave d\'une liste, null quand elle est vide', () {
    expect(worstLevel(const []), isNull);
    expect(
      worstLevel(const [
        SensorAlert(sensorName: 'a', kind: AlertKind.airing),
        SensorAlert(sensorName: 'a', kind: AlertKind.silent),
      ]),
      AlertLevel.important,
    );
    expect(
      worstLevel(const [SensorAlert(sensorName: 'a', kind: AlertKind.frost)]),
      AlertLevel.critical,
    );
  });
}
