import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/read_health.dart';
import 'package:home/logic/reading.dart';

void main() {
  final vNow = DateTime(2026, 12, 7, 14);

  test('un tour réussi remet la série à zéro, un tour manqué l\'allonge', () {
    final vHealth = const ReadHealth()
        .record('Salon', vNow, pOk: false)
        .record('Salon', vNow.add(const Duration(minutes: 5)), pOk: false)
        .record('Salon', vNow.add(const Duration(minutes: 10)), pOk: false);

    expect(vHealth.of('Salon').streak, 3);
    expect(vHealth.of('Salon').lastOk, isNull);

    final vBack = vHealth.record('Salon', vNow.add(const Duration(minutes: 15)), pOk: true);

    expect(vBack.of('Salon').streak, 0);
    expect(vBack.of('Salon').lastOk, vNow.add(const Duration(minutes: 15)));
    expect(vBack.of('Salon').today(vNow).ok, 1);
    expect(vBack.of('Salon').today(vNow).missed, 3);
  });

  test('chaque capteur a sa propre santé', () {
    final vHealth = const ReadHealth().record('A', vNow, pOk: true).record('B', vNow, pOk: false);

    expect(vHealth.of('A').streak, 0);
    expect(vHealth.of('B').streak, 1);
    expect(vHealth.of('inconnu').lastTry, isNull);
  });

  test('la part de tours réussis se calcule sur les jours demandés', () {
    var vHealth = const ReadHealth();
    for (var vTurn = 0; vTurn < 3; vTurn++) {
      vHealth = vHealth.record('A', vNow.subtract(const Duration(days: 10)), pOk: false);
    }
    vHealth = vHealth.record('A', vNow, pOk: true).record('A', vNow, pOk: true);
    vHealth = vHealth.record('A', vNow, pOk: true).record('A', vNow, pOk: false);

    expect(vHealth.of('A').rateOver(7, vNow), 0.75);
    expect(vHealth.of('A').rateOver(14, vNow), closeTo(3 / 7, 1e-9));
    expect(const SensorHealth().rateOver(7, vNow), isNull);
  });

  test('les jours trop anciens sont oubliés', () {
    final vHealth = const ReadHealth()
        .record('A', vNow.subtract(const Duration(days: 30)), pOk: true)
        .record('A', vNow, pOk: true);

    expect(vHealth.of('A').days.keys, ['2026-12-07']);
  });

  test('le fichier s\'écrit et se relit, abîmé il redevient vide', () {
    final vHealth = const ReadHealth()
        .record('Salon', vNow, pOk: true)
        .record('Salon', vNow.add(const Duration(minutes: 5)), pOk: false);

    final vRead = parseReadHealth(readHealthJson(vHealth));

    expect(vRead.of('Salon').streak, 1);
    expect(vRead.of('Salon').lastOk, vNow);
    expect(vRead.of('Salon').today(vNow).ok, 1);
    expect(vRead.of('Salon').today(vNow).missed, 1);
    expect(parseReadHealth('pas du json').sensors, isEmpty);
    expect(parseReadHealth('{"version": 2}').sensors, isEmpty);
    expect(parseReadHealth('{"version": 1, "capteurs": []}').sensors, isEmpty);
    expect(
      parseReadHealth(
        '{"version":1,"capteurs":{"A":{"serie":-3,"jours":{"2026-12-07":[1]}}}}',
      ).of('A').days,
      isEmpty,
    );
  });

  test('le tour n\'a lieu qu\'une fois l\'intervalle écoulé, à 30 secondes près', () {
    expect(readRoundDue(vNow, null, 15), isTrue);
    expect(readRoundDue(vNow.add(const Duration(minutes: 5)), vNow, 15), isFalse);
    expect(readRoundDue(vNow.add(const Duration(minutes: 10)), vNow, 15), isFalse);
    expect(readRoundDue(vNow.add(const Duration(minutes: 14, seconds: 40)), vNow, 15), isTrue);
    expect(readRoundDue(vNow.add(const Duration(minutes: 5)), vNow, 5), isTrue);
  });

  group('relevé automatique', () {
    Sensor sensor(double pFirst, double pLast, {double pHumFirst = 50, double pHumLast = 50}) =>
        Sensor(
          name: 'Salon',
          readings: [
            Reading(at: vNow, temp: pFirst, humidity: pHumFirst),
            Reading(at: vNow.add(const Duration(minutes: 5)), temp: pLast, humidity: pHumLast),
          ],
        );

    test('une mesure qui monte de 0,5 °C ou de 3 % en un tour bouge', () {
      expect(isMoving([sensor(19, 19.4)]), isFalse);
      expect(isMoving([sensor(19, 19.5)]), isTrue);
      expect(isMoving([sensor(19, 19, pHumLast: 53)]), isTrue);
      expect(isMoving([const Sensor(name: 'Vide')]), isFalse);
    });

    test('la nuit sans mouvement, le rythme est de 15 minutes, sinon de 5', () {
      expect(adaptiveReadMinutes(DateTime(2026, 12, 7, 2), moving: false), 15);
      expect(adaptiveReadMinutes(DateTime(2026, 12, 7, 23), moving: false), 15);
      expect(adaptiveReadMinutes(DateTime(2026, 12, 7, 2), moving: true), 5);
      expect(adaptiveReadMinutes(DateTime(2026, 12, 7, 14), moving: false), 5);
      expect(adaptiveReadMinutes(DateTime(2026, 12, 7, 6), moving: false), 5);
    });
  });

  group('qualité de la liaison', () {
    SensorHealth rounds(int pOk, int pMissed) {
      var vHealth = const SensorHealth();
      for (var vIndex = 0; vIndex < pOk; vIndex++) {
        vHealth = vHealth.record(vNow, pOk: true);
      }
      for (var vIndex = 0; vIndex < pMissed; vIndex++) {
        vHealth = vHealth.record(vNow, pOk: false);
      }

      return vHealth;
    }

    test('sans tour, rien à dire', () {
      expect(linkQuality(const SensorHealth(), vNow), isNull);
    });

    test('six tours manqués d\'affilée : injoignable', () {
      expect(linkQuality(rounds(3, 6), vNow), LinkQuality.lost);
      expect(linkQuality(rounds(3, 5), vNow), isNot(LinkQuality.lost));
    });

    test('moins de six tours sur dix réussis, sur au moins douze : fragile', () {
      final vFragile = const SensorHealth().record(vNow, pOk: false).record(vNow, pOk: true);
      var vHealth = vFragile;
      for (var vIndex = 0; vIndex < 4; vIndex++) {
        vHealth = vHealth.record(vNow, pOk: false).record(vNow, pOk: true);
      }
      for (var vIndex = 0; vIndex < 4; vIndex++) {
        vHealth = vHealth.record(vNow, pOk: false).record(vNow, pOk: false).record(vNow, pOk: true);
      }

      expect(linkQuality(vHealth, vNow), LinkQuality.fragile);
      expect(linkQuality(rounds(11, 1), vNow), LinkQuality.good);
      expect(linkQuality(rounds(5, 3), vNow), LinkQuality.good);
    });
  });

  test('un tour sans aucun capteur passe des manqués aux tours loin de la maison', () {
    final vHealth = const ReadHealth()
        .record('Salon', vNow, pOk: true)
        .record('Salon', vNow, pOk: false)
        .record('Cave', vNow, pOk: false)
        .markAway(['Salon', 'Cave'], vNow);

    final vToday = vHealth.of('Salon').today(vNow);
    expect(vToday.ok, 1);
    expect(vToday.missed, 0);
    expect(vToday.away, 1);
    expect(vToday.total, 1);
    expect(vHealth.of('Salon').streak, 0);
    expect(vHealth.of('Cave').today(vNow).away, 1);

    // Rien à reclasser : la santé ne change pas
    final vSame = vHealth.markAway(['Salon'], vNow);
    expect(vSame.of('Salon').today(vNow).away, 1);
    expect(const SensorHealth().markAway(vNow).days, isEmpty);
  });

  test('les tours loin de la maison se relisent, un ancien fichier à deux nombres aussi', () {
    final vHealth = const ReadHealth()
        .record('Salon', vNow, pOk: false)
        .markAway(['Salon'], vNow)
        .record('Salon', vNow, pOk: true);

    final vBack = parseReadHealth(readHealthJson(vHealth));
    expect(vBack.of('Salon').today(vNow).away, 1);
    expect(vBack.of('Salon').today(vNow).ok, 1);

    final vOld = parseReadHealth(
      '{"version": 1, "capteurs": {"Salon": {"serie": 0, "jours": {"2026-12-07": [3, 2]}}}}',
    );
    expect(vOld.of('Salon').today(vNow).missed, 2);
    expect(vOld.of('Salon').today(vNow).away, 0);
  });

  test('beaucoup de tours sans aucun capteur ne rendent pas la liaison fragile', () {
    var vHealth = const ReadHealth();
    for (var vRound = 0; vRound < 20; vRound++) {
      vHealth = vHealth.record('Salon', vNow, pOk: false).markAway(['Salon'], vNow);
    }
    for (var vRound = 0; vRound < 12; vRound++) {
      vHealth = vHealth.record('Salon', vNow, pOk: true);
    }

    expect(linkQuality(vHealth.of('Salon'), vNow), LinkQuality.good);
  });
}
