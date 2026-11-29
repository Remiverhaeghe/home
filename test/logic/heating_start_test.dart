import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/comfort.dart';
import 'package:home/logic/heating_start.dart';
import 'package:home/logic/house_calendar.dart';
import 'package:home/logic/insights.dart';
import 'package:home/logic/plan.dart';

void main() {
  // Dimanche 29 novembre 2026, 22 h : la prochaine plage de confort est lundi 7 h.
  final vNow = DateTime(2026, 11, 29, 22);
  const vRoom = Room(acHost: 'h', schedule: defaultSchedule);
  const vSlow = HeatingTime(median: Duration(minutes: 60), count: 5);

  test('l\'avance vient du temps de chauffe mesuré et du degré à gagner', () {
    final vStart = heatingStart(pRoom: vRoom, pTime: vSlow, pNow: vNow)!;

    expect(vStart.slotAt, DateTime(2026, 11, 30, 7));
    expect(vStart.rise, 4);
    expect(vStart.lead, const Duration(minutes: 80));
    expect(vStart.startAt, DateTime(2026, 11, 30, 5, 40));
  });

  test('une pièce plus froide que le profil de nuit demande plus d\'avance', () {
    final vStart = heatingStart(pRoom: vRoom, pTime: vSlow, pNow: vNow, pCurrentTemp: 15)!;

    expect(vStart.rise, 6);
    expect(vStart.lead, const Duration(minutes: 120));
    expect(vStart.startAt, DateTime(2026, 11, 30, 5));
  });

  test('une pièce plus chaude que le profil de nuit ne change pas le départ', () {
    final vStart = heatingStart(pRoom: vRoom, pTime: vSlow, pNow: vNow, pCurrentTemp: 19)!;

    expect(vStart.rise, 4);
  });

  test('sans temps de chauffe mesuré, aucune heure n\'est inventée', () {
    expect(heatingStart(pRoom: vRoom, pTime: null, pNow: vNow), isNull);
  });

  test('sans plage de confort, rien', () {
    const vNight = Room(
      acHost: 'h',
      schedule: [
        ScheduleSlot(weekdays: {1, 2, 3, 4, 5, 6, 7}, minute: 0, profile: ProfileKind.night),
      ],
    );

    expect(heatingStart(pRoom: vNight, pTime: vSlow, pNow: vNow), isNull);
  });

  test('une pièce déjà en confort avant la plage n\'a rien à chauffer', () {
    const vAlways = Room(
      acHost: 'h',
      schedule: [
        ScheduleSlot(weekdays: {1, 2, 3, 4, 5, 6, 7}, minute: 0, profile: ProfileKind.comfort),
        ScheduleSlot(weekdays: {1, 2, 3, 4, 5, 6, 7}, minute: 420, profile: ProfileKind.comfort),
      ],
    );

    expect(heatingStart(pRoom: vAlways, pTime: vSlow, pNow: vNow), isNull);
  });

  test('la plage de demain est annoncée quand celle d\'aujourd\'hui est passée', () {
    final vLate = DateTime(2026, 11, 30, 8);

    final vStart = heatingStart(pRoom: vRoom, pTime: vSlow, pNow: vLate);

    expect(vStart, isNotNull);
    expect(vStart!.slotAt, DateTime(2026, 12, 1, 7));
  });

  test('le calendrier décide du planning du jour : un jour de repos suit celui du dimanche', () {
    const vWeekdays = Room(
      acHost: 'h',
      schedule: [
        ScheduleSlot(weekdays: {1, 2, 3, 4, 5, 6}, minute: 420, profile: ProfileKind.comfort),
        ScheduleSlot(weekdays: {1, 2, 3, 4, 5, 6}, minute: 1350, profile: ProfileKind.night),
        ScheduleSlot(weekdays: {7}, minute: 600, profile: ProfileKind.comfort),
        ScheduleSlot(weekdays: {7}, minute: 1350, profile: ProfileKind.night),
      ],
    );
    final vCalendar = HouseCalendar(overrides: {DateTime(2026, 11, 30): DayOverride.rest});

    final vStart = heatingStart(
      pRoom: vWeekdays,
      pTime: vSlow,
      pNow: vNow,
      pCalendar: vCalendar,
    )!;

    expect(vStart.slotAt, DateTime(2026, 11, 30, 10));
  });
}
