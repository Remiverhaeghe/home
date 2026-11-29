import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/house_calendar.dart';
import 'package:home/logic/weekend_mode.dart';

void main() {
  final vSaturday = DateTime(2026, 12, 5);
  final vSunday = DateTime(2026, 12, 6);

  group('le week-end à venir', () {
    test('en semaine, c\'est le prochain', () {
      for (final vDay in [
        DateTime(2026, 11, 30),
        DateTime(2026, 12, 2),
        DateTime(2026, 12, 4, 23),
      ]) {
        final vWeekend = comingWeekend(vDay);

        expect(vWeekend.saturday, vSaturday, reason: '$vDay');
        expect(vWeekend.sunday, vSunday, reason: '$vDay');
      }
    });

    test('le samedi et le dimanche, c\'est celui en cours', () {
      expect(comingWeekend(DateTime(2026, 12, 5, 9)).saturday, vSaturday);
      expect(comingWeekend(DateTime(2026, 12, 6, 20)).saturday, vSaturday);
      expect(comingWeekend(DateTime(2026, 12, 6, 20)).sunday, vSunday);
    });

    test('le changement de mois et d\'année est géré', () {
      final vWeekend = comingWeekend(DateTime(2026, 12, 30));

      expect(vWeekend.saturday, DateTime(2027, 1, 2));
      expect(vWeekend.sunday, DateTime(2027, 1, 3));
    });
  });

  group('décision du week-end', () {
    final vNow = DateTime(2026, 12, 2, 10);

    test('les deux jours sont décidés, et le jour de repos suit le planning du dimanche', () {
      final vCalendar = withWeekend(const HouseCalendar(), DayOverride.rest, vNow);

      expect(vCalendar.overrides, {vSaturday: DayOverride.rest, vSunday: DayOverride.rest});
      expect(vCalendar.kindOf(vSaturday), DayKind.rest);
      expect(weekendDecision(vCalendar, vNow), DayOverride.rest);
    });

    test('les décisions passées disparaissent, les futures restent', () {
      final vCalendar = withWeekend(
        HouseCalendar(
          overrides: {
            DateTime(2026, 11, 1): DayOverride.rest,
            DateTime(2026, 12, 24): DayOverride.remote,
          },
        ),
        DayOverride.rest,
        vNow,
      );

      expect(vCalendar.overrides.keys, containsAll([vSaturday, vSunday, DateTime(2026, 12, 24)]));
      expect(vCalendar.overrides.containsKey(DateTime(2026, 11, 1)), isFalse);
    });

    test('le retour au planning ordinaire ne touche que ce week-end', () {
      final vCalendar = withoutWeekend(
        HouseCalendar(
          overrides: {
            vSaturday: DayOverride.rest,
            vSunday: DayOverride.rest,
            DateTime(2026, 12, 24): DayOverride.remote,
          },
        ),
        vNow,
      );

      expect(vCalendar.overrides, {DateTime(2026, 12, 24): DayOverride.remote});
      expect(weekendDecision(vCalendar, vNow), isNull);
    });

    test('un seul jour décidé, ou deux choix différents, ne forment pas une décision', () {
      expect(
        weekendDecision(HouseCalendar(overrides: {vSaturday: DayOverride.rest}), vNow),
        isNull,
      );
      expect(
        weekendDecision(
          HouseCalendar(overrides: {vSaturday: DayOverride.rest, vSunday: DayOverride.remote}),
          vNow,
        ),
        isNull,
      );
      expect(weekendDecision(const HouseCalendar(), vNow), isNull);
    });

    test('le reste du calendrier est gardé', () {
      final vCalendar = withWeekend(
        const HouseCalendar(remoteWeekdays: {2}, holidays: HolidayRule.saturday),
        DayOverride.normal,
        vNow,
      );

      expect(vCalendar.remoteWeekdays, {2});
      expect(vCalendar.holidays, HolidayRule.saturday);
      expect(weekendDecision(vCalendar, vNow), DayOverride.normal);
    });
  });
}
