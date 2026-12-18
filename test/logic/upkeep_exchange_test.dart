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
    final vJson = export([Reminder(name: 'Piles', everyDays: 7, lastDone: DateTime(2026, 12))]);

    expect((vJson['items'] as List).single['everyMonths'], 1);
  });

  test('un rappel d\'usage ou sans nom exploitable reste dans Home', () {
    final vJson = export([
      Reminder.usage(name: 'Ramonage poêle', pHours: 200, lastDone: DateTime(2026, 11)),
      Reminder(name: '???', everyDays: 30, lastDone: DateTime(2026, 11)),
    ]);

    expect(vJson['items'], isEmpty);
  });

  group('fichier de Jalon', () {
    final vNow = DateTime(2026, 12, 18);
    String file(List<Map<String, Object?>> pItems, {String pSource = 'jalon'}) =>
        jsonEncode({'format': 'jalon-echeances', 'version': 1, 'source': pSource, 'items': pItems});

    test('un entretien de Jalon devient un rappel, un nom connu est laissé', () {
      final vPlan = planUpkeepImport(
        file([
          {
            'id': 'jalon:1',
            'family': 'upkeep',
            'name': 'Chaudière',
            'everyMonths': 12,
            'last': '2026-05-10',
          },
          {'id': 'jalon:2', 'family': 'upkeep', 'name': 'Ramonage', 'everyMonths': 12},
          {'id': 'jalon:3', 'family': 'upkeep', 'name': 'Filtres clim', 'everyMonths': 3},
          {'id': 'jalon:4', 'family': 'warranty', 'name': 'Lave-linge', 'warrantyMonths': 24},
          {'id': 'jalon:5', 'family': 'upkeep', 'name': 'Sans rythme', 'everyMonths': 0},
          'pas un élément',
        ]),
        [Reminder(name: 'filtres CLIM', everyDays: 90, lastDone: vNow)],
        vNow,
      )!;

      expect(vPlan.known, 1);
      expect(vPlan.added.map((pItem) => pItem.name), ['Chaudière', 'Ramonage']);
      expect(vPlan.added.first.everyDays, 365);
      expect(vPlan.added.first.lastDone, DateTime(2026, 5, 10));
      expect(vPlan.added.last.lastDone, vNow);
    });

    test('un autre fichier ou un export de Home lui-même est refusé', () {
      expect(planUpkeepImport('{', const [], vNow), isNull);
      expect(planUpkeepImport('{"format": "autre"}', const [], vNow), isNull);
      expect(planUpkeepImport(file(const [], pSource: 'home'), const [], vNow), isNull);
      expect(planUpkeepImport(file(const []), const [], vNow)!.added, isEmpty);
    });
  });
}
