import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/read_health.dart';
import 'package:home/logic/sensor_link.dart';

void main() {
  final vNow = DateTime(2026, 12, 24, 12);

  SensorHealth health({required int ok, required int missed}) {
    var rHealth = const SensorHealth();
    for (var vIndex = 0; vIndex < ok; vIndex++) {
      rHealth = rHealth.record(DateTime(2026, 12, 23, 8, vIndex), pOk: true);
    }
    for (var vIndex = 0; vIndex < missed; vIndex++) {
      rHealth = rHealth.record(DateTime(2026, 12, 23, 9, vIndex), pOk: false);
    }

    return rHealth;
  }

  test('sans tour compté, la liaison est inconnue', () {
    expect(linkLevel(const SensorHealth(), vNow), LinkLevel.unknown);
  });

  test('presque tous les tours réussis : bonne', () {
    expect(linkLevel(health(ok: 19, missed: 1), vNow), LinkLevel.good);
  });

  test('un tour sur cinq manqué : fragile', () {
    expect(linkLevel(health(ok: 8, missed: 2), vNow), LinkLevel.shaky);
  });

  test('moins de 40 % de réussite : perdue', () {
    expect(linkLevel(health(ok: 3, missed: 7), vNow), LinkLevel.lost);
  });

  test('une longue série de tours manqués d\'affilée : perdue malgré une bonne semaine', () {
    final vHealth = health(ok: 50, missed: linkLostStreak);

    expect(linkLevel(vHealth, vNow), LinkLevel.lost);
  });
}
