import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/reading.dart';
import 'package:home/logic/room_day_dial.dart';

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
}
