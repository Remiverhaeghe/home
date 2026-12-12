import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/read_outage.dart';

void main() {
  test('la notification donne l\'heure de la dernière lecture quand on la connaît', () {
    final vNotice = silentSensorsNotice([
      (name: 'Cave', silent: const Duration(hours: 3)),
    ], pNow: DateTime(2026, 12, 12, 20, 5));

    expect(vNotice.body, contains('Cave (3 h, dernière lecture à 17 h 05)'));
  });

  test('sans heure, le texte reste celui d\'avant', () {
    final vNotice = silentSensorsNotice([(name: 'Cave', silent: const Duration(hours: 3))]);

    expect(vNotice.body, contains('Cave (3 h)'));
  });
}
