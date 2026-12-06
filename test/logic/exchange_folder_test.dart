import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/alert_history.dart';
import 'package:home/logic/alerts.dart';
import 'package:home/logic/exchange_folder.dart';
import 'package:home/logic/reading.dart';

void main() {
  group('noms de fichiers', () {
    test('un fichier de relevés rend l\'identifiant de son appareil', () {
      expect(exchangeFileFor('a1b2c3'), 'home-releves-a1b2c3.json');
      expect(exchangeTagOf('home-releves-a1b2c3.json'), 'a1b2c3');
      expect(alertsFileFor('a1b2c3'), 'home-alertes-a1b2c3.jsonl');
      expect(alertsTagOf('home-alertes-a1b2c3.jsonl'), 'a1b2c3');
    });

    test('tout autre nom est refusé', () {
      expect(exchangeTagOf('home-releves-.json'), isNull);
      expect(exchangeTagOf('home-releves-A1B2C3.json'), isNull);
      expect(exchangeTagOf('home-releves-a1b2c3.json.tmp'), isNull);
      expect(exchangeTagOf('.home-releves-a1b2c3.json.tmp'), isNull);
      expect(exchangeTagOf('capteurs.json'), isNull);
      expect(exchangeTagOf('home-releves-../x.json'), isNull);
      expect(alertsTagOf('home-releves-a1b2c3.json'), isNull);
    });

    test('un nouvel identifiant a six chiffres hexadécimaux et sert de nom', () {
      final vTag = newDeviceTag(Random(7));

      expect(vTag, matches(RegExp(r'^[0-9a-f]{6}$')));
      expect(exchangeTagOf(exchangeFileFor(vTag)), vTag);
      expect(newDeviceTag(Random(7)), vTag);
      expect(newDeviceTag(Random(8)), isNot(vTag));
    });
  });

  group('dépôt dû', () {
    final vNow = DateTime(2026, 11, 29, 12);

    test('sans dépôt précédent, il est dû', () {
      expect(exchangeDue(null, vNow), isTrue);
    });

    test('il est dû à partir de dix minutes', () {
      expect(exchangeDue(vNow.subtract(const Duration(minutes: 9)), vNow), isFalse);
      expect(exchangeDue(vNow.subtract(const Duration(minutes: 10)), vNow), isTrue);
    });
  });

  group('relevé le plus récent', () {
    Sensor sensor(String pName, List<DateTime> pTimes) => Sensor(
      name: pName,
      readings: [for (final vAt in pTimes) Reading(at: vAt, temp: 20, humidity: 50)],
    );

    test('la date la plus récente de tous les capteurs', () {
      final vLatest = latestReading([
        sensor('a', [DateTime(2026, 11, 29, 10), DateTime(2026, 11, 29, 11)]),
        sensor('b', [DateTime(2026, 11, 29, 11, 30)]),
        sensor('c', const []),
      ]);

      expect(vLatest, DateTime(2026, 11, 29, 11, 30));
    });

    test('sans relevé, aucune date', () {
      expect(latestReading(const []), isNull);
      expect(latestReading([sensor('a', const [])]), isNull);
    });
  });

  group('alertes du relais', () {
    AlertEntry entry(int pHour) =>
        AlertEntry(at: DateTime(2026, 11, 29, pHour), sensorName: 'Salon', kind: AlertKind.frost);

    test('seules les alertes d\'après la dernière vue sont nouvelles', () {
      final vNew = unseenAlerts([entry(8), entry(9), entry(10)], DateTime(2026, 11, 29, 9));

      expect(vNew.map((pEntry) => pEntry.at.hour), [10]);
    });

    test('à la première lecture, aucune alerte ancienne ne réveille le téléphone', () {
      expect(unseenAlerts([entry(8), entry(9)], null), isEmpty);
    });

    test('une alerte du relais devient une alerte de notification', () {
      final vAlert = alertOf(entry(8));

      expect(vAlert.sensorName, 'Salon');
      expect(vAlert.kind, AlertKind.frost);
    });
  });

  group('problème de dossier', () {
    test('un refus d\'Android dit quoi faire', () {
      expect(
        folderProblem('Permission denied', 13),
        contains('accès refusé par Android (code 13)'),
      );
      expect(folderProblem('Operation not permitted', 1), contains('tous les fichiers'));
    });

    test('un autre échec garde le message et le code du système', () {
      expect(folderProblem('introuvable', 2), 'dossier inutilisable (introuvable, code 2)');
      expect(folderProblem('introuvable', null), 'dossier inutilisable (introuvable)');
    });
  });

  group('téléphone relais muet', () {
    final vNow = DateTime(2026, 12, 6, 14);

    test('aucun relevé jamais venu : pas d\u2019alerte', () {
      expect(relayPhoneSilentAlert(null, vNow), isNull);
    });

    test('un relevé de moins de trois heures : pas d\u2019alerte', () {
      expect(
        relayPhoneSilentAlert(vNow.subtract(const Duration(hours: 2, minutes: 59)), vNow),
        isNull,
      );
    });

    test('trois heures de silence : alerte avec le nombre d\u2019heures', () {
      final vAlert = relayPhoneSilentAlert(vNow.subtract(const Duration(hours: 3)), vNow)!;

      expect(vAlert.kind, AlertKind.relayPhoneSilent);
      expect(vAlert.value, 3);
      expect(alertSummary([vAlert]), 'Téléphone relais muet depuis 3 h');
      expect(defaultAlertLevel(AlertKind.relayPhoneSilent), AlertLevel.important);
    });

    test('un long silence donne ses heures entières', () {
      final vAlert = relayPhoneSilentAlert(
        vNow.subtract(const Duration(hours: 26, minutes: 40)),
        vNow,
      )!;

      expect(vAlert.value, 26);
    });
  });
}
