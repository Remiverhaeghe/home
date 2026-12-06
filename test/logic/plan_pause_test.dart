import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/plan_pause.dart';

void main() {
  test('jusqu\'à demain : 6 h du lendemain, ou 6 h le jour même avant cette heure', () {
    expect(tomorrowMorning(DateTime(2026, 12, 7, 14)), DateTime(2026, 12, 8, 6));
    expect(tomorrowMorning(DateTime(2026, 12, 7, 2)), DateTime(2026, 12, 7, 6));
    expect(tomorrowMorning(DateTime(2026, 12, 31, 23)), DateTime(2027, 1, 1, 6));
  });

  test('la pause court jusqu\'à sa fin, pas au-delà', () {
    final vUntil = DateTime(2026, 12, 7, 17);

    expect(isPauseActive(null, vUntil), isFalse);
    expect(isPauseActive(vUntil, DateTime(2026, 12, 7, 16, 59)), isTrue);
    expect(isPauseActive(vUntil, vUntil), isFalse);
  });

  test('la pause s\'écrit et se relit ; un fichier abîmé ne donne aucune pause', () {
    final vUntil = DateTime(2026, 12, 7, 17, 30);

    expect(parsePause(pauseJson(vUntil)), vUntil);
    expect(parsePause('pas du json'), isNull);
    expect(parsePause('{"jusqua": 12}'), isNull);
    expect(parsePause('[]'), isNull);
  });
}
