import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/heating_costs.dart';
import 'package:home/logic/house.dart';
import 'package:home/logic/reading.dart';
import 'package:home/logic/room_day_dial.dart';
import 'package:home/logic/rooms.dart';

Reading _at(DateTime pAt, double pTemp) => Reading(at: pAt, temp: pTemp, humidity: 50);

void main() {
  final vNow = DateTime(2026, 12, 5, 14, 30);

  test('chaque heure d\'horloge porte la moyenne de ses relevés', () {
    final vDial = dayDial([
      _at(DateTime(2026, 12, 5, 8, 10), 18),
      _at(DateTime(2026, 12, 5, 8, 50), 20),
      _at(DateTime(2026, 12, 5, 14, 5), 22),
    ], vNow);

    expect(vDial.hours[8], 19);
    expect(vDial.hours[14], 22);
    expect(vDial.hours[3], isNull);
    expect(vDial.currentHour, 14);
    expect(vDial.lowest, 19);
    expect(vDial.highest, 22);
  });

  test('un relevé de plus de 24 heures ou du futur est ignoré', () {
    final vDial = dayDial([
      _at(DateTime(2026, 12, 4, 14, 10), 10),
      _at(DateTime(2026, 12, 5, 15, 0), 30),
      _at(DateTime(2026, 12, 4, 15, 0), 17),
    ], vNow);

    expect(vDial.hours[14], isNull);
    expect(vDial.hours[15], 17);
  });

  test('sans relevé, le cadran est vide', () {
    final vDial = dayDial(const [], vNow);

    expect(vDial.isEmpty, isTrue);
    expect(vDial.lowest, isNull);
    expect(vDial.highest, isNull);
  });

  group('dialMarks', () {
    const vParis = HouseLocation(label: 'Paris', latitude: 48.85, longitude: 2.35);

    test('heures creuses qui passent minuit', () {
      final vMarks = dialMarks(vNow, pOffPeak: const OffPeak(startHour: 22, endHour: 6));

      expect(vMarks.cheap[22], isTrue);
      expect(vMarks.cheap[2], isTrue);
      expect(vMarks.cheap[6], isFalse);
      expect(vMarks.cheap[14], isFalse);
      expect(vMarks.hasCheap, isTrue);
      expect(vMarks.hasSun, isFalse);
    });

    test('heures creuses dans la journée', () {
      final vMarks = dialMarks(vNow, pOffPeak: const OffPeak(startHour: 12, endHour: 14));

      expect(
        [
          for (var vH = 0; vH < 24; vH++)
            if (vMarks.cheap[vH]) vH,
        ],
        [12, 13],
      );
    });

    test('le soleil de décembre à Paris se lève vers 8 h et se couche vers 16 h 55', () {
      final vMarks = dialMarks(vNow, pLocation: vParis);

      expect(vMarks.hasSun, isTrue);
      expect(vMarks.sunrise, inInclusiveRange(7, 9));
      expect(vMarks.sunset, inInclusiveRange(15.5, 17.5));
      expect(vMarks.hasCheap, isFalse);
    });

    test('sans plage valide ni lieu, aucun repère', () {
      expect(dialMarks(vNow).isEmpty, isTrue);
      expect(dialMarks(vNow, pOffPeak: const OffPeak(startHour: 5, endHour: 5)).isEmpty, isTrue);
    });
  });

  test('roomsDay rassemble les relevés des capteurs de chaque pièce', () {
    final vSensors = [
      Sensor(name: 'a', readings: [_at(DateTime(2026, 12, 5, 8, 10), 18)]),
      Sensor(name: 'b', readings: [_at(DateTime(2026, 12, 5, 8, 40), 20)]),
      Sensor(name: 'c', readings: [_at(DateTime(2026, 12, 5, 9, 10), 25)]),
    ];
    const vRange = HumidityRange(40, 60);
    final vRooms = [
      const RoomStatus(
        room: 'Salon',
        floor: 0,
        sensors: ['a', 'b'],
        temp: 19,
        humidity: 50,
        range: vRange,
      ),
      const RoomStatus(
        room: 'Cave',
        floor: 0,
        sensors: ['c'],
        temp: 25,
        humidity: 50,
        range: vRange,
      ),
    ];

    final vDays = roomsDay(vRooms, vSensors, vNow);

    expect(vDays.map((pDay) => pDay.room), ['Salon', 'Cave']);
    expect(vDays[0].dial.hours[8], 19);
    expect(vDays[0].dial.hours[9], isNull);
    expect(vDays[1].dial.hours[9], 25);
  });

  test('les heures du plus bas et du plus haut', () {
    final vHours = List<double?>.filled(24, null)
      ..[6] = 16.5
      ..[15] = 21
      ..[20] = 21;
    final vDial = DayDial(hours: vHours, currentHour: 10);

    expect(vDial.lowestHour, 6);
    // À égalité, la première heure
    expect(vDial.highestHour, 15);
    expect(DayDial(hours: List<double?>.filled(24, null), currentHour: 0).lowestHour, isNull);
    expect(DayDial(hours: List<double?>.filled(24, null), currentHour: 0).highestHour, isNull);
  });
}
