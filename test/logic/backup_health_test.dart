import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/backup_health.dart';

void main() {
  final vNow = DateTime(2026, 11, 29, 20);

  test('l\'âge se compte en jours calendaires', () {
    expect(backupAgeDays(null, vNow), isNull);
    expect(backupAgeDays(DateTime(2026, 11, 29, 8), vNow), 0);
    expect(backupAgeDays(DateTime(2026, 11, 28, 23), vNow), 1);
    expect(backupAgeDays(DateTime(2026, 12, 5), vNow), 0);
  });

  test('l\'avertissement part au-delà de 30 jours, ou sans sauvegarde', () {
    expect(backupStale(null, vNow), isTrue);
    expect(backupStale(DateTime(2026, 10, 30), vNow), isFalse);
    expect(backupStale(DateTime(2026, 10, 29), vNow), isTrue);
  });

  test('les fichiers qui ne sont pas du JSON sont listés dans l\'ordre', () {
    expect(unreadableFiles({'b.json': '{"a":1}', 'z.json': '{pas', 'c.json': ''}), [
      'c.json',
      'z.json',
    ]);
    expect(unreadableFiles({}), isEmpty);
  });

  test('le rappel du dimanche n\'existe que le dimanche et quand la sauvegarde est ancienne', () {
    final vSunday = DateTime(2026, 12, 6, 20);
    expect(backupReminder(null, vSunday), 'Aucune sauvegarde faite depuis cet appareil.');
    expect(
      backupReminder(DateTime(2026, 10, 1), vSunday),
      'Dernière sauvegarde il y a 66 jours.',
    );
    expect(backupReminder(DateTime(2026, 12, 1), vSunday), isNull);
    expect(backupReminder(null, DateTime(2026, 12, 7, 20)), isNull);
  });
}
