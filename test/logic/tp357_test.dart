import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/tp357.dart';

void main() {
  group('mesure en direct', () {
    test('température et humidité sont lues dans la trame', () {
      final vValue = parseLiveFrame([0xC2, 0x00, 0x00, 0xEB, 0x00, 0x3D, 0x00]);

      expect(vValue!.temp, 23.5);
      expect(vValue.humidity, 61);
    });

    test('une température négative est lue avec son signe', () {
      final vValue = parseLiveFrame([0xC2, 0, 0, 0xCC, 0xFF, 80]);

      expect(vValue!.temp, -5.2);
      expect(vValue.humidity, 80);
    });

    test('une autre trame, trop courte ou hors norme est ignorée', () {
      expect(parseLiveFrame([0xA7, 0, 0, 0xEB, 0, 61]), isNull);
      expect(parseLiveFrame([0xC2, 0, 0, 0xEB, 0]), isNull);
      expect(parseLiveFrame([]), isNull);
      expect(parseLiveFrame([0xC2, 0, 0, 0xEB, 0, 101]), isNull);
    });

    test('la limite de 100 % est acceptée', () {
      expect(parseLiveFrame([0xC2, 0, 0, 0xEB, 0, 100])!.humidity, 100);
    });
  });

  group('noms de capteurs', () {
    test('un TP357 est reconnu, sans tenir compte des majuscules', () {
      expect(isTp357Name('TP357 (1A2B)'), isTrue);
      expect(isTp357Name('tp357 (1A2B)'), isTrue);
      expect(isTp357Name('TP359 (1A2B)'), isFalse);
      expect(isTp357Name(''), isFalse);
    });
  });

  group('demande d\'historique', () {
    test('chaque période a son opération et son octet de contrôle', () {
      expect(historyRequest(HistoryPeriod.day), [0xA7, 0x01, 0x00, 0x7A]);
      expect(historyRequest(HistoryPeriod.week), [0xA6, 0x01, 0x00, 0x6A]);
      expect(historyRequest(HistoryPeriod.year), [0xA8, 0x01, 0x00, 0x8A]);
    });
  });

  group('trame d\'historique', () {
    const vFrame = [
      0xA7, 0x10, 0x00, 0x00, //
      0xEB, 0x00, 0x3D,
      0xFF, 0xFF, 0xFF,
      0xCC, 0xFF, 0x50,
    ];

    test('les relevés sont lus, un relevé vide vaut null', () {
      final vRecords = parseHistoryFrame(vFrame, HistoryPeriod.day)!;

      expect(vRecords, hasLength(3));
      expect(vRecords[0]!.temp, 23.5);
      expect(vRecords[0]!.humidity, 61);
      expect(vRecords[1], isNull);
      expect(vRecords[2]!.temp, -5.2);
      expect(vRecords[2]!.humidity, 80);
    });

    test('une trame d\'une autre période ou trop courte est refusée', () {
      expect(parseHistoryFrame(vFrame, HistoryPeriod.week), isNull);
      expect(parseHistoryFrame([0xA7, 0x10], HistoryPeriod.day), isNull);
    });

    test('un relevé coupé en fin de trame est laissé de côté', () {
      final vRecords = parseHistoryFrame([
        0xA7,
        0,
        0,
        0,
        0xEB,
        0x00,
        0x3D,
        0xEB,
      ], HistoryPeriod.day);

      expect(vRecords, hasLength(1));
    });

    test('une trame sans relevé donne une liste vide', () {
      expect(parseHistoryFrame([0xA8, 0, 0, 0], HistoryPeriod.year), isEmpty);
    });
  });

  test('l\'hexadécimal est sur deux chiffres, séparé par des espaces', () {
    expect(hexOf([0xA7, 0x01, 0x00, 0x7A]), 'a7 01 00 7a');
    expect(hexOf([]), '');
  });

  test('la trame se note en hexadécimal, de quoi chercher la pile dans ses octets', () {
    expect(
      frameTrace([0xC2, 0x01, 0x00, 0xE1, 0x00, 0x30, 0x05]),
      'trame de 7 octets : c2 01 00 e1 00 30 05',
    );
  });

  test('le journal dit si le niveau de pile standard est exposé', () {
    expect(
      servicesTrace([
        (
          id: '00001800-0000-1000-8000-00805f9b34fb',
          characteristics: ['00002a00-0000-1000-8000-00805f9b34fb'],
        ),
        (
          id: '0000180f-0000-1000-8000-00805f9b34fb',
          characteristics: ['00002a19-0000-1000-8000-00805f9b34fb'],
        ),
      ]),
      'services : 2, niveau de pile standard présent (00001800, 0000180f)',
    );
    expect(
      servicesTrace([
        (
          id: '0000180f-0000-1000-8000-00805f9b34fb',
          characteristics: ['00002a00-0000-1000-8000-00805f9b34fb'],
        ),
      ]),
      contains('absent'),
    );
  });

  test('l\'annonce d\'un capteur est écrite en hexadécimal, ou « aucun » quand elle est vide', () {
    expect(
      advertisementTrace(
        'TP357S (5D8A)',
        {
          '0000fe59': [0x0a, 0x1b],
        },
        [0x01, 0xff],
      ),
      'annonce de TP357S (5D8A) : données de service 0000fe59 : 0a 1b, données du fabricant 01 ff, pile décodée inconnue',
    );
    expect(
      advertisementTrace('TP357S (5D8A)', {}, []),
      'annonce de TP357S (5D8A) : données de service aucun, données du fabricant aucun, pile décodée inconnue',
    );
    expect(hexBytes([0, 255]), '00 ff');
  });

  test('le palier de pile se lit dans l\'octet 4 des données du fabricant', () {
    expect(parseAdvertisementBattery([0xc2, 0x00, 0x01, 0x02, 0x00]), Tp357Battery.low);
    expect(parseAdvertisementBattery([0xc2, 0x00, 0x01, 0x02, 0x05]), Tp357Battery.medium);
    expect(parseAdvertisementBattery([0xc2, 0x00, 0x01, 0x02, 0x02]), Tp357Battery.full);
    expect(parseAdvertisementBattery([0xc2, 0x00, 0x01, 0x02, 0x03]), isNull);
    expect(parseAdvertisementBattery([0xc2, 0x00, 0x01, 0x02]), isNull);
  });

  test('la ligne d\'annonce donne la pile décodée', () {
    expect(
      advertisementTrace('TP357 (1A2B)', {}, [0xc2, 0x00, 0x01, 0x02, 0x02]),
      contains('pile décodée full'),
    );
  });

  test('le relevé du protocole n\'écrit jamais dans la mise à jour du micrologiciel', () {
    expect(isProbeWritableService('00010203-0405-0607-0809-0a0b0c0d1910'), isTrue);
    expect(isProbeWritableService('000001BF-0000-1000-8000-00805f9b34fb'), isTrue);
    expect(isProbeWritableService('0000fe59-0000-1000-8000-00805f9b34fb'), isFalse);
    expect(isProbeWritableService('00001800-0000-1000-8000-00805f9b34fb'), isFalse);
  });

  test('la ligne d\'une caractéristique liste ses droits', () {
    expect(
      characteristicTrace(
        service: 's',
        characteristic: 'c',
        readable: false,
        write: false,
        writeNoResponse: true,
        notify: true,
        indicate: false,
      ),
      'service s, caractéristique c : écriture sans réponse, notification',
    );
    expect(
      characteristicTrace(
        service: 's',
        characteristic: 'c',
        readable: false,
        write: false,
        writeNoResponse: false,
        notify: false,
        indicate: false,
      ),
      'service s, caractéristique c : aucun droit',
    );
  });

  test('l\'annonce réelle d\'un TP357S à pile pleine est décodée pleine', () {
    // Données du fabricant relevées sur un TP357S : identifiant, température, humidité, puis les
    // octets où se lit la pile.
    expect(
      parseAdvertisementBattery([0xc2, 0xc9, 0x00, 0x2d, 0x22, 0x0b, 0x01]),
      Tp357Battery.full,
    );
  });
}
