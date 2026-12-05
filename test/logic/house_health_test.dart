import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/house_health.dart';
import 'package:home/logic/read_health.dart';

void main() {
  final vNow = DateTime(2026, 12, 5, 15);

  test('tous les capteurs répondent : état bon, avec la part des lectures du jour', () {
    final vHealth = const ReadHealth()
        .record('A', DateTime(2026, 12, 5, 14, 30), pOk: true)
        .record('B', DateTime(2026, 12, 5, 14, 40), pOk: true)
        .record('B', DateTime(2026, 12, 5, 14, 50), pOk: false);

    final vSummary = summarizeHealth(vHealth, vNow);

    expect(vSummary.total, 2);
    expect(vSummary.answering, 2);
    expect(vSummary.level, HealthLevel.ok);
    expect(vSummary.todayRate, closeTo(2 / 3, 0.001));
  });

  test('un capteur muet depuis plus d\'une heure : à surveiller, tous muets : mauvais', () {
    final vSome = const ReadHealth()
        .record('A', DateTime(2026, 12, 5, 14, 30), pOk: true)
        .record('B', DateTime(2026, 12, 5, 12), pOk: true);
    final vNone = const ReadHealth().record('A', DateTime(2026, 12, 5, 9), pOk: true);

    expect(summarizeHealth(vSome, vNow).answering, 1);
    expect(summarizeHealth(vSome, vNow).level, HealthLevel.warn);
    expect(summarizeHealth(vNone, vNow).level, HealthLevel.bad);
  });

  test('sans capteur suivi, rien à signaler', () {
    final vSummary = summarizeHealth(const ReadHealth(), vNow);

    expect(vSummary.level, HealthLevel.ok);
    expect(vSummary.todayRate, isNull);
  });

  test('l\'envoi de nuit est en retard au-delà de 36 h ou s\'il n\'est jamais parti', () {
    expect(nightlyIsStale(null, vNow), isTrue);
    expect(nightlyIsStale(vNow.subtract(const Duration(hours: 30)), vNow), isFalse);
    expect(nightlyIsStale(vNow.subtract(const Duration(hours: 37)), vNow), isTrue);
  });
}
