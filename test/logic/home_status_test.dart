import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/house.dart';
import 'package:home/logic/home_status.dart';
import 'package:home/logic/reading.dart';
import 'package:home/logic/why_cold.dart';

final _now = DateTime(2026, 12, 7, 12);

const _house = House(
  places: {
    'Salon': SensorPlace(room: 'Salon'),
    'Chambre': SensorPlace(room: 'Chambre'),
    'Dehors': SensorPlace(outdoor: true),
  },
);

Sensor _steady(String pName, double pTemp) => Sensor(
  name: pName,
  readings: [
    for (var vMinutes = 120; vMinutes >= 0; vMinutes -= 10)
      Reading(
        at: _now.subtract(Duration(minutes: vMinutes)),
        temp: pTemp,
        humidity: 50,
      ),
  ],
);

void main() {
  group('état de la maison', () {
    test('rien à dire sur une maison calme sans semaine d\'avant', () {
      final vStatus = homeStatus(pSensors: [_steady('Salon', 21)], pHouse: _house, pNow: _now);

      expect(vStatus.alerts, 0);
      expect(vStatus.climsOn, 0);
      expect(vStatus.stoveOn, isNull);
      expect(vStatus.isEmpty, isFalse, reason: 'la tendance de la semaine est connue');
    });

    test('sans relevé, le bandeau se tait', () {
      final vStatus = homeStatus(pSensors: const [], pHouse: _house, pNow: _now);

      expect(vStatus.isEmpty, isTrue);
    });

    test('une clim ou le poêle allumés comptent', () {
      final vStatus = homeStatus(
        pSensors: const [],
        pHouse: _house,
        pNow: _now,
        pClimsOn: 2,
        pStoveOn: true,
      );

      expect(vStatus.climsOn, 2);
      expect(vStatus.stoveOn, isTrue);
      expect(vStatus.isEmpty, isFalse);
    });

    test('la plus fraîche, la plus chaude et la moyenne des pièces', () {
      final vStatus = homeStatus(
        pSensors: [_steady('Salon', 21), _steady('Chambre', 17)],
        pHouse: _house,
        pNow: _now,
      );

      expect(vStatus.lowest, 17);
      expect(vStatus.highest, 21);
      expect(vStatus.mean, 19);
      expect(homeStatus(pSensors: const [], pHouse: _house, pNow: _now).lowest, isNull);
      expect(homeStatus(pSensors: const [], pHouse: _house, pNow: _now).mean, isNull);
    });

    test('un gel compte parmi les alertes', () {
      final vStatus = homeStatus(pSensors: [_steady('Salon', -2)], pHouse: _house, pNow: _now);

      expect(vStatus.alerts, greaterThanOrEqualTo(1));
    });
  });

  group('pièces froides', () {
    test('les pièces sous 19 °C, la plus froide d\'abord, avec la cause du dehors', () {
      final vOutdoor = [Reading(at: _now, temp: 12, humidity: 80)];
      final vCold = coldRooms(
        pSensors: [_steady('Salon', 21), _steady('Chambre', 17), _steady('Dehors', 12)],
        pHouse: _house,
        pNow: _now,
        pOutdoor: vOutdoor,
      );

      expect(vCold.map((pRoom) => pRoom.room), ['Chambre']);
      expect(vCold.single.temp, 17);
      expect(vCold.single.causes.single.cause, ColdCause.outdoorCold);
    });

    test('une pièce froide sans cause nette est listée sans cause', () {
      final vCold = coldRooms(pSensors: [_steady('Chambre', 17)], pHouse: _house, pNow: _now);

      expect(vCold.single.causes, isEmpty);
    });

    test('trois pièces sont rangées de la plus froide à la moins froide', () {
      const vHouse = House(
        places: {
          'A': SensorPlace(room: 'A'),
          'B': SensorPlace(room: 'B'),
          'C': SensorPlace(room: 'C'),
        },
      );
      final vCold = coldRooms(
        pSensors: [_steady('A', 18), _steady('B', 15), _steady('C', 17)],
        pHouse: vHouse,
        pNow: _now,
      );

      expect(vCold.map((pRoom) => pRoom.room), ['B', 'C', 'A']);
    });

    test('aucune pièce froide : liste vide', () {
      expect(coldRooms(pSensors: [_steady('Salon', 21)], pHouse: _house, pNow: _now), isEmpty);
    });
  });
}
