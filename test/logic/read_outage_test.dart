import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/read_health.dart';
import 'package:home/logic/read_outage.dart';

void main() {
  group('cause probable', () {
    test('le Bluetooth, l\'accès et la localisation passent avant le reste', () {
      expect(readCause(pRadio: 'poweredOff', pExempt: true), ReadCause.bluetoothOff);
      expect(readCause(pRadio: 'unauthorized', pExempt: true), ReadCause.noPermission);
      expect(readCause(pRadio: 'locationServicesDisabled', pExempt: false), ReadCause.locationOff);
    });

    test('radio prête : l\'économie de batterie, sinon les capteurs eux-mêmes', () {
      expect(readCause(pRadio: 'ready', pExempt: false), ReadCause.batterySaver);
      expect(readCause(pRadio: 'ready', pExempt: true), ReadCause.silent);
      expect(readCause(pRadio: 'unknown', pExempt: true), ReadCause.silent);
    });

    test('chaque cause a son texte', () {
      for (final vCause in ReadCause.values) {
        expect(readCauseText(vCause), isNotEmpty);
      }
    });
  });

  test('le dernier relevé réussi est le plus récent de tous les capteurs', () {
    final vHealth = const ReadHealth()
        .record('A', DateTime(2026, 12, 4, 9), pOk: true)
        .record('B', DateTime(2026, 12, 4, 11), pOk: true)
        .record('B', DateTime(2026, 12, 4, 12), pOk: false)
        .record('C', DateTime(2026, 12, 4, 13), pOk: false);

    expect(lastReadOk(vHealth), DateTime(2026, 12, 4, 11));
    expect(lastReadOk(const ReadHealth()), isNull);
  });

  test('la durée se lit en minutes, heures ou jours', () {
    expect(outageDuration(const Duration(minutes: 40)), '40 min');
    expect(outageDuration(const Duration(hours: 3)), '3 h');
    expect(outageDuration(const Duration(hours: 3, minutes: 5)), '3 h 05');
    expect(outageDuration(const Duration(days: 2)), '2 j');
    expect(outageDuration(const Duration(days: 2, hours: 4)), '2 j 4 h');
  });

  test('l\'épisode s\'écrit au troisième tour, après une heure, puis toutes les six heures', () {
    expect(
      [
        for (var vRounds = 1; vRounds <= 150; vRounds++)
          if (shouldLogOutage(vRounds)) vRounds,
      ],
      [3, 12, 72, 144],
    );
  });

  test('la ligne d\'épisode donne la durée, le nombre de capteurs et la cause', () {
    expect(
      outageEntry(
        DateTime(2026, 12, 7, 9, 5),
        pFollowed: 4,
        pFor: const Duration(hours: 3, minutes: 10),
        pCause: ReadCause.bluetoothOff,
      ),
      '2026-12-07 09:05 Relevé en arrière-plan interrompu depuis 3 h 10 : 4 capteur(s) sur 4 '
      'sans mesure. Cause probable : Bluetooth coupé',
    );
  });

  test('la reprise dit combien de temps le relevé a été interrompu', () {
    expect(
      resumeEntry(DateTime(2026, 12, 7, 9, 5), const Duration(minutes: 55)),
      '2026-12-07 09:05 Relevé en arrière-plan repris après 55 min d\'interruption',
    );
  });

  test('les capteurs isolés tiennent sur une seule ligne, avec leur nom court', () {
    expect(
      silentSensorsEntry(DateTime(2026, 12, 7, 9, 5), [
        (rank: 2, name: 'TP357S (5D8A)', misses: 3),
        (rank: 4, name: 'TP357S (1C20)', misses: 12),
      ], TimeoutException('pas de mesure')),
      '2026-12-07 09:05 Relevé en arrière-plan : capteur 2 (TP357S (5D8A), 3 tours), '
      '4 (TP357S (1C20), 12 tours) sans mesure (TimeoutException)',
    );
  });

  group('notification', () {
    final vNow = DateTime(2026, 12, 7, 12);

    test('pas avant deux heures d\'interruption', () {
      expect(outageNotifyDue(const Duration(minutes: 119), null, vNow), isFalse);
      expect(outageNotifyDue(const Duration(hours: 2), null, vNow), isTrue);
    });

    test('Bluetooth coupé, accès refusé ou localisation coupée : dès un quart d\'heure', () {
      const vCauses = [ReadCause.bluetoothOff, ReadCause.noPermission, ReadCause.locationOff];
      const vShort = Duration(minutes: 14);
      const vQuarter = Duration(minutes: 15);

      for (final vCause in vCauses) {
        expect(outageNotifyDue(vShort, null, vNow, pCause: vCause), isFalse);
        expect(outageNotifyDue(vQuarter, null, vNow, pCause: vCause), isTrue);
      }
      expect(outageNotifyDue(vQuarter, null, vNow, pCause: ReadCause.batterySaver), isFalse);
    });

    test('Bluetooth coupé : le texte dit de le rallumer', () {
      final vNotice = outageNotice(const Duration(minutes: 20), ReadCause.bluetoothOff);

      expect(vNotice.title, 'Bluetooth coupé : les capteurs ne sont plus relevés');
      expect(vNotice.body, contains('Rallume le Bluetooth'));
    });

    test('Bluetooth coupé : pas de nouvelle alerte avant six heures', () {
      final vLast = vNow.subtract(const Duration(hours: 2));

      expect(
        outageNotifyDue(const Duration(hours: 3), vLast, vNow, pCause: ReadCause.bluetoothOff),
        isFalse,
      );
    });

    test('puis toutes les six heures seulement', () {
      const vLong = Duration(hours: 5);

      expect(outageNotifyDue(vLong, vNow.subtract(const Duration(hours: 5)), vNow), isFalse);
      expect(outageNotifyDue(vLong, vNow.subtract(const Duration(hours: 6)), vNow), isTrue);
    });

    test('le texte annonce la durée et la cause', () {
      final vNotice = outageNotice(const Duration(hours: 3), ReadCause.batterySaver);

      expect(vNotice.title, 'Relevé interrompu depuis 3 h');
      expect(vNotice.body, contains('économie de batterie'));
    });
  });

  group('capteurs isolés muets', () {
    final vNow = DateTime(2026, 12, 5, 15);
    final vHealth = const ReadHealth()
        .record('Salon', DateTime(2026, 12, 5, 14, 50), pOk: true)
        .record('Cave', DateTime(2026, 12, 5, 10), pOk: true)
        .record('Cave', DateTime(2026, 12, 5, 14), pOk: false)
        .record('Grenier', DateTime(2026, 12, 4, 15), pOk: true);

    test(
      'seuls les capteurs sans relevé depuis deux heures sont signalés, le plus ancien d\'abord',
      () {
        final vSilent = silentSensors(vHealth, ['Salon', 'Cave', 'Grenier', 'Jamais lu'], vNow);

        expect(vSilent.map((pS) => pS.name), ['Grenier', 'Cave']);
        expect(vSilent.last.silent, const Duration(hours: 5));
      },
    );

    test('la notification nomme les capteurs et dit que les autres répondent', () {
      final vOne = silentSensorsNotice([(name: 'Cave', silent: const Duration(hours: 5))]);
      final vTwo = silentSensorsNotice([
        (name: 'Grenier', silent: const Duration(days: 1)),
        (name: 'Cave', silent: const Duration(hours: 5)),
      ]);

      expect(vOne.title, 'Un capteur ne répond plus');
      expect(vOne.body, contains('Cave (5 h)'));
      expect(vOne.body, contains('Les autres capteurs répondent'));
      expect(vTwo.title, '2 capteurs ne répondent plus');
      expect(vTwo.body, contains('Grenier (1 j), Cave (5 h)'));
    });
  });

  test('une reprise ne s\'écrit qu\'après une interruption écrite', () {
    expect(shouldLogResume(1), isFalse);
    expect(shouldLogResume(2), isFalse);
    expect(shouldLogResume(3), isTrue);
    expect(readCauseText(ReadCause.silent), contains('téléphone loin de la maison'));
  });
}
