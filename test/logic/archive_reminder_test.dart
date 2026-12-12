import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/archive_reminder.dart';

void main() {
  final vNow = DateTime(2026, 12, 12);

  test('une clé jamais vérifiée est à vérifier', () {
    expect(archiveKeyCheckDue(null, vNow), isTrue);
  });

  test('une clé vérifiée il y a moins de trois mois est à jour', () {
    expect(archiveKeyCheckDue(DateTime(2026, 10, 1), vNow), isFalse);
  });

  test('à 90 jours, le contrôle est dû', () {
    expect(archiveKeyCheckDue(vNow.subtract(const Duration(days: 90)), vNow), isTrue);
    expect(archiveKeyCheckDue(vNow.subtract(const Duration(days: 89)), vNow), isFalse);
  });
}
