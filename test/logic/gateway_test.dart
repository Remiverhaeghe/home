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
}
