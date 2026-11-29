import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/maintenance_log.dart';

void main() {
  test('une entrée ajoutée passe en tête', () {
    final vLog = addMaintenance([
      MaintenanceEntry(name: 'Filtres', at: DateTime(2026, 10, 1)),
    ], MaintenanceEntry(name: 'Piles', at: DateTime(2026, 11, 1)));

    expect(vLog.map((pEntry) => pEntry.name), ['Piles', 'Filtres']);
  });

  test('le carnet garde au plus le nombre d\'entrées prévu', () {
    var vLog = <MaintenanceEntry>[];
    for (var vIndex = 0; vIndex < maintenanceLogMax + 5; vIndex++) {
      vLog = addMaintenance(
        vLog,
        MaintenanceEntry(
          name: 'E$vIndex',
          at: DateTime(2026, 1, 1).add(Duration(days: vIndex)),
        ),
      );
    }

    expect(vLog, hasLength(maintenanceLogMax));
    expect(vLog.first.name, 'E${maintenanceLogMax + 4}');
  });

  test('l\'intervalle réel est la moyenne des écarts, null avec une seule entrée', () {
    final vLog = [
      MaintenanceEntry(name: 'Filtres', at: DateTime.utc(2026, 11, 1)),
      MaintenanceEntry(name: 'Filtres', at: DateTime.utc(2026, 10, 1)),
      MaintenanceEntry(name: 'Filtres', at: DateTime.utc(2026, 8, 2)),
      MaintenanceEntry(name: 'Piles', at: DateTime.utc(2026, 9, 1)),
    ];

    expect(actualInterval(vLog, 'Filtres'), closeTo(45.5, 1e-9));
    expect(actualInterval(vLog, 'Piles'), isNull);
    expect(actualInterval(vLog, 'Inconnu'), isNull);
  });

  test('le fichier se relit, du plus récent au plus ancien, sans les entrées abîmées', () {
    final vBack = parseMaintenanceLog(
      maintenanceLogJson([
        MaintenanceEntry(name: 'A', at: DateTime(2026, 1, 1)),
        MaintenanceEntry(name: 'B', at: DateTime(2026, 6, 1)),
      ]),
    );
    final vPartial = parseMaintenanceLog(
      '[{"nom":"Bon","le":"2026-03-01T00:00:00.000"},{"nom":"","le":"2026-03-01"},{"nom":"X","le":"pas une date"},3]',
    );

    expect(vBack.map((pEntry) => pEntry.name), ['B', 'A']);
    expect(vPartial.map((pEntry) => pEntry.name), ['Bon']);
    expect(parseMaintenanceLog('pas du json'), isEmpty);
  });
}
