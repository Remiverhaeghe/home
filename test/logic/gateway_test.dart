import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/gateway.dart';

void main() {
  test('une passerelle n\'est prête qu\'au réseau de la maison, avec un port et un jeton', () {
    expect(const Gateway(host: '192.168.1.40', token: 'abcdefgh').isValid, isTrue);
    expect(const Gateway(host: '8.8.8.8', token: 'abcdefgh').isValid, isFalse);
    expect(const Gateway(host: '192.168.1.40', token: 'court').isValid, isFalse);
    expect(const Gateway(host: '192.168.1.40', port: 80, token: 'abcdefgh').isValid, isFalse);
  });

  test('la reprise part d\'une semaine, puis de la dernière avec un chevauchement', () {
    final vNow = DateTime(2026, 12, 18, 12);
    expect(const Gateway().since(vNow), DateTime(2026, 12, 11, 12));
    expect(Gateway(lastSync: vNow).since(vNow), DateTime(2026, 12, 18, 11, 50));
  });

  test('le réglage s\'écrit et se relit ; un fichier abîmé donne une passerelle vide', () {
    final vGateway = Gateway(
      host: '192.168.1.40',
      port: 8400,
      token: 'abcdefgh',
      lastSync: DateTime(2026, 12, 18, 9),
    );
    final vBack = parseGateway(gatewayJson(vGateway));
    expect(vBack.host, '192.168.1.40');
    expect(vBack.port, 8400);
    expect(vBack.token, 'abcdefgh');
    expect(vBack.lastSync, DateTime(2026, 12, 18, 9));
    expect(parseGateway('{pas du json').host, '');
    expect(parseGateway('[]').port, defaultGatewayPort);
    expect(parseGateway('{"host": 3, "port": "x"}').port, defaultGatewayPort);
    expect(const Gateway().copyWith(token: 'zzzzzzzz').token, 'zzzzzzzz');
  });

  test('seuls les relevés complets et plausibles des capteurs connus sont gardés', () {
    final vBody = jsonEncode({
      'version': 1,
      'readings': [
        {'sensor': 'TP357S (B5D0)', 'at': '2026-12-17T10:00:00', 'temp': 19.5, 'humidity': 55},
        {'sensor': 'tp357s (b5d0) ', 'at': '2026-12-17T10:05:00', 'temp': 19.6, 'humidity': 55},
        {'sensor': 'Inconnu', 'at': '2026-12-17T10:00:00', 'temp': 19.5, 'humidity': 55},
        {'sensor': 'TP357S (B5D0)', 'at': 'hier', 'temp': 19.5, 'humidity': 55},
        {'sensor': 'TP357S (B5D0)', 'at': '2026-12-17T10:10:00', 'temp': 99, 'humidity': 55},
        {'sensor': 'TP357S (B5D0)', 'at': '2026-12-17T10:10:00', 'temp': 19, 'humidity': 120},
        {'sensor': 'TP357S (B5D0)', 'at': '2026-12-17T10:10:00', 'temp': '19', 'humidity': 50},
        'pas un relevé',
      ],
    });
    final vReadings = parseGatewayReadings(vBody, {'TP357S (B5D0)'});

    expect(vReadings, hasLength(2));
    expect(vReadings.first.sensor, 'TP357S (B5D0)');
    expect(vReadings.first.reading.at, DateTime(2026, 12, 17, 10));
    expect(vReadings.first.reading.humidity, 55);
    expect(vReadings.last.sensor, 'tp357s (b5d0)');
  });

  test('une réponse illisible ne donne aucun relevé', () {
    expect(parseGatewayReadings('{', {'A'}), isEmpty);
    expect(parseGatewayReadings('[]', {'A'}), isEmpty);
    expect(parseGatewayReadings('{"readings": 3}', {'A'}), isEmpty);
  });

  group('état de la passerelle', () {
    final vNow = DateTime(2026, 12, 18, 12);
    String status(List<Map<String, Object?>> pSensors) => jsonEncode({'capteurs': pSensors});

    test('les capteurs entendus depuis moins de trois heures sont comptés', () {
      final vState = parseGatewayState(
        status([
          {'sensor': 'A', 'count': 9, 'last': '2026-12-18T11:55:00'},
          {'sensor': 'B', 'count': 9, 'last': '2026-12-18T08:00:00'},
          {'sensor': 'C', 'count': 1, 'last': 'illisible'},
          {'sensor': 'D', 'count': 1},
        ]),
        vNow,
      )!;

      expect(vState.total, 4);
      expect(vState.heard, 1);
      expect(vState.newest, DateTime(2026, 12, 18, 11, 55));
      expect(vState.isPartial, isTrue);
      expect(vState.isSilent, isFalse);
    });

    test('rien d\'entendu, ou aucun capteur : la passerelle est muette', () {
      final vOld = parseGatewayState(
        status([
          {'sensor': 'A', 'last': '2026-12-17T08:00:00'},
        ]),
        vNow,
      )!;
      final vEmpty = parseGatewayState(status([]), vNow)!;

      expect(vOld.isSilent, isTrue);
      expect(vOld.isPartial, isFalse);
      expect(vEmpty.isSilent, isTrue);
      expect(vEmpty.newest, isNull);
    });

    test('une réponse qui n\'en est pas une ne donne aucun état', () {
      expect(parseGatewayState('{', vNow), isNull);
      expect(parseGatewayState('[]', vNow), isNull);
      expect(parseGatewayState('{"capteurs": 3}', vNow), isNull);
      expect(parseGatewayState('{"capteurs": [1, "x"]}', vNow)!.total, 0);
    });

    test('l\'état est écrit et relu avec le réglage, la passerelle muette est repérée', () {
      final vGateway = Gateway(
        host: '192.168.1.40',
        token: 'abcdefgh',
        lastSync: vNow,
        state: GatewayState(heard: 0, total: 2, newest: DateTime(2026, 12, 18, 3)),
      );
      final vBack = parseGateway(gatewayJson(vGateway));

      expect(vBack.state!.heard, 0);
      expect(vBack.state!.total, 2);
      expect(vBack.state!.newest, DateTime(2026, 12, 18, 3));
      expect(vBack.isSilent, isTrue);
      expect(parseGateway(gatewayJson(const Gateway(host: '192.168.1.40'))).state, isNull);
      expect(Gateway(host: '192.168.1.40', token: 'abcdefgh', lastSync: vNow).isSilent, isFalse);
      expect(
        const Gateway(
          host: '192.168.1.40',
          token: 'abcdefgh',
          state: GatewayState(heard: 0, total: 1),
        ).isSilent,
        isFalse,
      );
    });
  });
}
