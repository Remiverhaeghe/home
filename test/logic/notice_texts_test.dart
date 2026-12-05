import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/backup_health.dart';
import 'package:home/logic/day_summary.dart';
import 'package:home/logic/house.dart';
import 'package:home/logic/notice_texts.dart';
import 'package:home/logic/reading.dart';
import 'package:home/logic/reports.dart';
import 'package:home/logic/rooms.dart';
import 'package:home/logic/tomorrow_advice.dart';
import 'package:home/logic/units.dart';

void main() {
  final vEnglish = Units(pLocale: 'en');
  final vNow = DateTime(2026, 12, 7, 20, 30);
  const vHouse = House(places: {'Salon': SensorPlace(room: 'Salon', floor: 0)});

  RoomStatus room(String pName, double pTemp, double pHumidity) => RoomStatus(
    room: pName,
    floor: 0,
    sensors: [pName],
    temp: pTemp,
    humidity: pHumidity,
    range: const HumidityRange(40, 60),
  );

  test('une langue inconnue retombe sur le français', () {
    expect(NoticeTexts.of('de'), isA<FrenchNoticeTexts>());
    expect(NoticeTexts.of('en'), isA<EnglishNoticeTexts>());
  });

  test('le résumé du matin s\'écrit en anglais', () {
    final vSummary = buildDaySummary([
      room('Salon', 21, 45),
      room('Cellier', 14, 72),
    ], pUnits: vEnglish)!;

    expect(vSummary.title, 'Home summary');
    expect(vSummary.body, contains('Coolest room: Cellier (14.0 °C).'));
    expect(vSummary.body, contains('Most humid room: Cellier (72 %).'));
    expect(vSummary.body, contains('1 room is outside the humidity range.'));
    expect(
      buildDaySummary([room('A', 20, 30), room('B', 20, 80)], pUnits: vEnglish)!.body,
      contains('2 rooms are outside the humidity range.'),
    );
    expect(
      buildDaySummary([room('A', 20, 50)], pUnits: vEnglish)!.body,
      contains('Humidity is fine everywhere.'),
    );
  });

  test('les bilans du soir et de la semaine s\'écrivent en anglais', () {
    final vSensors = [
      Sensor(
        name: 'Salon',
        readings: [
          Reading(at: DateTime(2026, 12, 7, 6), temp: 17, humidity: 60),
          Reading(at: DateTime(2026, 12, 7, 15), temp: 22, humidity: 45),
          Reading(at: DateTime(2026, 12, 1, 15), temp: 19, humidity: 45),
        ],
      ),
    ];

    final vEvening = buildEveningSummary(vSensors, vHouse, vNow, pUnits: vEnglish)!;
    expect(vEvening.title, "Today's report");
    expect(vEvening.body, contains('Coldest: Salon (17.0 °C at 06:00).'));
    expect(vEvening.body, contains('Warmest: Salon (22.0 °C at 15:00).'));
    expect(vEvening.body, contains('Most humid: Salon (60 % at 06:00).'));

    final vWeekly = buildWeeklySummary(vSensors, vHouse, vNow, pUnits: vEnglish)!;
    expect(vWeekly.title, "This week's report");
    expect(vWeekly.body, contains('Average temperature:'));
    expect(vWeekly.body, contains('Coolest room: Salon'));
  });

  test('les conseils de demain et le rappel de sauvegarde s\'écrivent en anglais', () {
    final vForecast = [
      for (var vHour = 0; vHour < 24; vHour++)
        Reading(at: DateTime(2026, 12, 8, vHour), temp: -3.5, humidity: 70),
    ];

    expect(tomorrowAdvice(pForecast: vForecast, pArchive: const [], pNow: vNow, pUnits: vEnglish), [
      'frost expected (-3.5 °C at the lowest)',
    ]);

    final vText = NoticeTexts.of('en');
    expect(vText.tomorrow('a ; b'), 'Tomorrow: a ; b.');
    expect(vText.tomorrowHot('30.0 °C'), 'hot day expected (30.0 °C)');
    expect(vText.tomorrowPreheat(20), 'colder night than usual, start heating 20 min earlier');
    final vSunday = DateTime(2026, 12, 6);
    expect(
      backupReminder(null, vSunday, pTexts: vText),
      'No backup has been made from this device.',
    );
    expect(
      backupReminder(DateTime(2026, 10, 1), vSunday, pTexts: vText),
      'Last backup 66 days ago.',
    );
  });
}
