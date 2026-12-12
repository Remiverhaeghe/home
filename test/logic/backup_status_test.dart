import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/archive_check.dart';
import 'package:home/logic/backup_status.dart';
import 'package:home/logic/house_health.dart' show HealthLevel;

void main() {
  final vNow = DateTime(2026, 12, 12);

  group('sauvegarde à la main', () {
    test('jamais faite : à surveiller', () {
      expect(backupStatus(null, vNow).level, HealthLevel.warn);
    });

    test('récente : bonne, ancienne : à surveiller', () {
      expect(backupStatus(DateTime(2026, 12, 1), vNow).level, HealthLevel.ok);
      expect(backupStatus(DateTime(2026, 11, 12), vNow).level, HealthLevel.warn);
    });
  });

  group('archive automatique', () {
    test('non voulue : rien n\'est affiché', () {
      expect(archiveStatus(pEnabled: false, pReport: null, pNow: vNow), isNull);
    });

    test('voulue mais jamais écrite : à surveiller', () {
      final vItem = archiveStatus(pEnabled: true, pReport: null, pNow: vNow);

      expect(vItem!.level, HealthLevel.warn);
      expect(vItem.at, isNull);
    });

    test('bien relue et récente : bonne ; en retard : à surveiller', () {
      expect(
        archiveStatus(
          pEnabled: true,
          pReport: ArchiveReport(at: DateTime(2026, 12, 7), files: 10),
          pNow: vNow,
        )!.level,
        HealthLevel.ok,
      );
      expect(
        archiveStatus(
          pEnabled: true,
          pReport: ArchiveReport(at: DateTime(2026, 11, 20), files: 10),
          pNow: vNow,
        )!.level,
        HealthLevel.warn,
      );
    });

    test('mal relue : mauvaise, avec les fichiers en cause', () {
      final vItem = archiveStatus(
        pEnabled: true,
        pReport: ArchiveReport(
          at: DateTime(2026, 12, 7),
          files: 9,
          problems: const ['pieces.json'],
        ),
        pNow: vNow,
      );

      expect(vItem!.level, HealthLevel.bad);
      expect(vItem.problems, ['pieces.json']);
    });
  });
}
