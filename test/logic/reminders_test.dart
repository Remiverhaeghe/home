import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/alerts.dart';
import 'package:home/logic/pellet_runs.dart';
import 'package:home/logic/reminders.dart';

void main() {
  final vStart = DateTime(2026, 11, 1, 18);
  final vReminder = Reminder(name: 'Filtres du salon', everyDays: 30, lastDone: vStart);

  test('l\'échéance tombe au début du jour, trente jours après', () {
    expect(vReminder.dueOn, DateTime(2026, 12, 1));
    expect(vReminder.isDue(DateTime(2026, 11, 30, 23)), isFalse);
    expect(vReminder.isDue(DateTime(2026, 12, 1)), isTrue);
  });

  test('les jours restants deviennent négatifs une fois l\'échéance passée', () {
    expect(vReminder.daysLeft(DateTime(2026, 11, 28, 12)), 3);
    expect(vReminder.daysLeft(DateTime(2026, 12, 1, 9)), 0);
    expect(vReminder.daysLeft(DateTime(2026, 12, 4, 9)), -3);
  });

  test('« fait » repart d\'aujourd\'hui', () {
    final vDone = vReminder.done(DateTime(2026, 12, 4, 9));

    expect(vDone.isDue(DateTime(2026, 12, 4, 10)), isFalse);
    expect(vDone.dueOn, DateTime(2027, 1, 3));
  });

  test('seuls les rappels échus donnent une alerte d\'entretien', () {
    final vOther = Reminder(name: 'Piles', everyDays: 365, lastDone: vStart);

    final vAlerts = dueReminderAlerts([vReminder, vOther], DateTime(2026, 12, 2));

    expect(vAlerts, hasLength(1));
    expect(vAlerts.single.sensorName, 'Filtres du salon');
    expect(vAlerts.single.kind, AlertKind.maintenance);
  });

  test('la liste s\'écrit et se relit, un rappel abîmé est ignoré', () {
    final vText = remindersJson([vReminder]).replaceFirst(
      ']',
      ',{"nom":"","jours":5,"fait":"2026-11-01"},{"nom":"X","jours":0,"fait":"2026-11-01"}]',
    );

    final vBack = parseReminders(vText);

    expect(vBack, hasLength(1));
    expect(vBack.single.name, 'Filtres du salon');
    expect(vBack.single.everyDays, 30);
    expect(vBack.single.lastDone, vStart);
    expect(parseReminders('pas du json'), isEmpty);
  });

  group('rappel selon les heures de marche du poêle', () {
    // 2 h par jour du 2 au 11 décembre ; l'entretien a été fait le 1er à 18 h
    final vRuns = PelletRuns(
      minutesByDay: {
        '2026-12-01': 300,
        for (var vDay = 2; vDay <= 11; vDay++) '2026-12-${vDay.toString().padLeft(2, '0')}': 120,
      },
    );
    final vUsage = Reminder.usage(
      name: 'Vider le cendrier',
      pHours: 30,
      lastDone: DateTime(2026, 12, 1, 18),
    );

    test('les heures restantes ne comptent pas la marche du jour de l\'entretien', () {
      expect(vUsage.hoursLeft(vRuns, DateTime(2026, 12, 11, 20)), closeTo(10, 0.001));
      expect(vUsage.byUsage, isTrue);
      expect(vUsage.everyHours, 30);
    });

    test('il est échu quand les heures sont atteintes, jamais sans journal de marche', () {
      expect(vUsage.isDue(DateTime(2026, 12, 11, 20), pRuns: vRuns), isFalse);
      expect(vUsage.isDue(DateTime(2026, 12, 16), pRuns: vRuns), isFalse);
      final vBusy = PelletRuns(minutesByDay: {'2026-12-05': 31 * 60});
      expect(vUsage.isDue(DateTime(2026, 12, 6), pRuns: vBusy), isTrue);
      expect(vUsage.hoursLeft(vBusy, DateTime(2026, 12, 6)), closeTo(-1, 0.001));
      expect(vUsage.isDue(DateTime(2027, 6, 1)), isFalse);
      expect(vUsage.hoursLeft(null, DateTime(2026, 12, 6)), isNull);
      expect(vReminder.hoursLeft(vRuns, DateTime(2026, 12, 6)), isNull);
    });

    test('« fait » repart des heures de marche d\'aujourd\'hui et garde l\'usage', () {
      final vDone = vUsage.done(DateTime(2026, 12, 11, 20));

      expect(vDone.everyHours, 30);
      expect(vDone.hoursLeft(vRuns, DateTime(2026, 12, 11, 20)), closeTo(30, 0.001));
    });

    test('il s\'écrit avec ses heures, se relit, et un nombre d\'heures hors bornes est ignoré', () {
      final vText = remindersJson([vUsage, vReminder]).replaceFirst(
        ']',
        ',{"nom":"X","heures":0,"fait":"2026-11-01"},{"nom":"Y","heures":9999,"fait":"2026-11-01"}]',
      );

      final vBack = parseReminders(vText);

      expect(vBack.map((pReminder) => pReminder.name), ['Vider le cendrier', 'Filtres du salon']);
      expect(vBack.first.everyHours, 30);
      expect(vBack.last.everyHours, isNull);
      expect(vBack.last.everyDays, 30);
    });

    test('une alerte d\'entretien n\'est donnée qu\'avec le journal de marche', () {
      final vBusy = PelletRuns(minutesByDay: {'2026-12-05': 31 * 60});
      final vNow = DateTime(2026, 12, 6);

      expect(dueReminderAlerts([vUsage], vNow), isEmpty);
      expect(
        dueReminderAlerts([vUsage], vNow, pRuns: vBusy).single.sensorName,
        'Vider le cendrier',
      );
    });
  });
}
