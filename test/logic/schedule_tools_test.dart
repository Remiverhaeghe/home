import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/boost.dart';
import 'package:home/logic/comfort.dart';
import 'package:home/logic/house_calendar.dart';
import 'package:home/logic/plan.dart';
import 'package:home/logic/schedule_tools.dart';

// 7 décembre 2026 : un lundi ; le 6 est un dimanche, le 5 un samedi.
final _monday = DateTime(2026, 12, 7);
final _sunday = DateTime(2026, 12, 6);

const _week = {1, 2, 3, 4, 5};

const _slots = [
  ScheduleSlot(weekdays: _week, minute: 390, profile: ProfileKind.comfort),
  ScheduleSlot(weekdays: _week, minute: 510, profile: ProfileKind.eco),
  ScheduleSlot(weekdays: {6, 7}, minute: 540, profile: ProfileKind.comfort),
  ScheduleSlot(weekdays: {6, 7}, minute: 1380, profile: ProfileKind.eco),
];

void main() {
  group('daySimulation', () {
    test('un jour de semaine donne minuit puis chaque changement', () {
      final vChanges = daySimulation(_slots, _monday);

      expect(vChanges.map((pChange) => pChange.minute), [0, 390, 510]);
      expect(vChanges.map((pChange) => pChange.profile), [
        ProfileKind.eco,
        ProfileKind.comfort,
        ProfileKind.eco,
      ]);
    });

    test('un jour férié suit le planning du dimanche', () {
      final vCalendar = HouseCalendar(overrides: {_monday: DayOverride.rest});

      final vChanges = daySimulation(_slots, _monday, pCalendar: vCalendar);

      expect(vChanges.map((pChange) => pChange.minute), [0, 540, 1380]);
    });

    test('sans plage ce jour-là, seul le profil de repli reste', () {
      final vChanges = daySimulation(const [], _monday);

      expect(vChanges, hasLength(1));
      expect(vChanges.single.profile, ProfileKind.eco);
    });
  });

  group('nextComfortStart', () {
    const vRoom = Room(acHost: 'h1', schedule: _slots);

    test("prend le début de confort d'aujourd'hui s'il est devant", () {
      final vStart = nextComfortStart(vRoom, DateTime(2026, 12, 7, 5), const HouseCalendar());

      expect(vStart, DateTime(2026, 12, 7, 6, 30));
    });

    test('passe à demain quand le confort du jour est commencé', () {
      final vStart = nextComfortStart(vRoom, DateTime(2026, 12, 7, 12), const HouseCalendar());

      expect(vStart, DateTime(2026, 12, 8, 6, 30));
    });

    test('suit le week-end quand demain est un samedi', () {
      final vStart = nextComfortStart(vRoom, DateTime(2026, 12, 4, 12), const HouseCalendar());

      expect(vStart, DateTime(2026, 12, 5, 9));
    });

    test('renvoie null sans plage de confort', () {
      const vNone = Room(acHost: 'h1');

      expect(nextComfortStart(vNone, _monday, const HouseCalendar()), isNull);
    });
  });

  group('copyDay', () {
    test('recopie les plages du lundi sur mardi et mercredi', () {
      final vSlots = copyDay(_slots, 1, {2, 3});

      final vTuesday = vSlots.where((pSlot) => pSlot.weekdays.contains(2)).map((p) => p.minute);
      expect(vTuesday.toList()..sort(), [390, 510]);
      expect(vSlots.where((pSlot) => pSlot.weekdays.contains(6)), hasLength(2));
    });

    test('remplace les plages du jour cible', () {
      final vSlots = copyDay(_slots, 6, {1});

      final vMonday = vSlots.where((pSlot) => pSlot.weekdays.contains(1)).toList();
      expect(vMonday.map((pSlot) => pSlot.minute).toList()..sort(), [540, 1380]);
    });

    test('ne touche à rien si la cible est le jour de départ', () {
      expect(copyDay(_slots, 1, {1}), same(_slots));
    });
  });

  group('restRange', () {
    test('marque chaque jour de la plage en repos', () {
      final vCalendar = restRange(const HouseCalendar(), _monday, DateTime(2026, 12, 9, 18));

      expect(vCalendar.overrides.keys, [
        DateTime(2026, 12, 7),
        DateTime(2026, 12, 8),
        DateTime(2026, 12, 9),
      ]);
      expect(vCalendar.kindOf(DateTime(2026, 12, 8)), DayKind.rest);
    });

    test('ignore une plage à l\'envers', () {
      const vCalendar = HouseCalendar();

      expect(restRange(vCalendar, _monday, _sunday), same(vCalendar));
    });

    test('ignore une plage trop longue', () {
      const vCalendar = HouseCalendar();
      final vEnd = _monday.add(const Duration(days: restRangeMax));

      expect(restRange(vCalendar, _monday, vEnd), same(vCalendar));
    });
  });

  group('boost malade', () {
    test('reste chaud toute la journée par défaut', () {
      expect(defaultBoost(BoostKind.sick), (temp: 22.0, minutes: 1440));
      expect(boostMaxFor(BoostKind.sick), sickMaxMinutes);
    });
  });
}
