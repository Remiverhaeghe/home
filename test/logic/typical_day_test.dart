import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/reading.dart';
import 'package:home/logic/typical_day.dart';

void main() {
  // Dimanche 29 novembre 2026 : les 30 jours d'avant couvrent plusieurs semaines.
  final vNow = DateTime(2026, 11, 29, 23, 59);

  Reading at(DateTime pAt, double pTemp) => Reading(at: pAt, temp: pTemp, humidity: 50);

  /// Deux relevés par heure, de 0 h à 23 h, le jour donné.
  List<Reading> day(DateTime pDay, double Function(int) pTemp) => [
    for (var vHour = 0; vHour < 24; vHour++) ...[
      at(DateTime(pDay.year, pDay.month, pDay.day, vHour, 5), pTemp(vHour)),
      at(DateTime(pDay.year, pDay.month, pDay.day, vHour, 35), pTemp(vHour) + 0.2),
    ],
  ];

  test('la semaine et le week-end sont moyennés à part, heure par heure', () {
    final vReadings = [
      ...day(DateTime(2026, 11, 23), (pHour) => 18), // lundi
      ...day(DateTime(2026, 11, 24), (pHour) => 20), // mardi
      ...day(DateTime(2026, 11, 28), (pHour) => 22), // samedi
    ];

    final vTypical = typicalDay(vReadings, vNow)!;

    expect(vTypical.weekday[8], closeTo(19.1, 1e-9));
    expect(vTypical.weekend[8], closeTo(22.1, 1e-9));
    expect(vTypical.weekdayDays, 2);
    expect(vTypical.weekendDays, 1);
    expect(vTypical.hasWeekday, isTrue);
    expect(vTypical.hasWeekend, isTrue);
  });

  test('une heure avec un seul relevé n\'est pas moyennée', () {
    final vReadings = [
      ...day(DateTime(2026, 11, 23), (_) => 18),
      at(DateTime(2026, 11, 28, 3, 0), 30),
    ];

    final vTypical = typicalDay(vReadings, vNow)!;

    expect(vTypical.weekend[3], isNull);
    expect(vTypical.hasWeekend, isFalse);
    expect(vTypical.hasWeekday, isTrue);
  });

  test('les relevés trop anciens ou à venir ne comptent pas', () {
    final vReadings = [
      ...day(DateTime(2026, 10, 1), (_) => 10),
      ...day(DateTime(2026, 11, 30), (_) => 10),
      ...day(DateTime(2026, 11, 25), (_) => 20),
    ];

    final vTypical = typicalDay(vReadings, vNow)!;

    expect(vTypical.weekday[0], closeTo(20.1, 1e-9));
    expect(vTypical.weekdayDays, 1);
  });

  test('sans assez d\'heures renseignées, pas de journée type', () {
    expect(typicalDay(const [], vNow), isNull);
    expect(typicalDay([at(DateTime(2026, 11, 25, 8), 20)], vNow), isNull);
  });
}
