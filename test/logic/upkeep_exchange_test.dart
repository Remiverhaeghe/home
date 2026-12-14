import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/reminders.dart';
import 'package:home/logic/upkeep_exchange.dart';

void main() {
  final vNow = DateTime(2026, 12, 10, 9);

  Map<String, dynamic> export(List<Reminder> pReminders) =>
      jsonDecode(upkeepExportJson(pReminders, vNow)) as Map<String, dynamic>;

  test('le nom devient un identifiant sans accent ni espace', () {
    expect(reminderSlug('Filtres clim Salon'), 'filtres-clim-salon');
    expect(reminderSlug('  Purge été !  '), 'purge-ete');
    expect(reminderSlug('???'), '');
  });

  test('un rappel au calendrier part avec sa périodicité en mois et son dernier passage', () {
    final vJson = export([
      Reminder(name: 'Filtres clim', everyDays: 90, lastDone: DateTime(2026, 11, 2, 14)),
    ]);

    expect(vJson['format'], 'jalon-echeances');
    expect(vJson['version'], 1);
    expect(vJson['source'], 'home');
    expect(vJson['exportedAt'], '2026-12-10');
    expect(vJson['items'], [
      {
        'id': 'home:filtres-clim',
        'family': 'upkeep',
        'name': 'Filtres clim',
        'everyMonths': 3,
        'last': '2026-11-02',
      },
    ]);
  });

  test('une périodicité courte vaut un mois au moins', () {
    final vJson = export([
      Reminder(name: 'Piles', everyDays: 7, lastDone: DateTime(2026, 12)),
    ]);

    expect((vJson['items'] as List).single['everyMonths'], 1);
  });

  test('un rappel d\'usage ou sans nom exploitable reste dans Home', () {
    final vJson = export([
      Reminder.usage(name: 'Ramonage poêle', pHours: 200, lastDone: DateTime(2026, 11)),
      Reminder(name: '???', everyDays: 30, lastDone: DateTime(2026, 11)),
    ]);

    expect(vJson['items'], isEmpty);
  });
}
