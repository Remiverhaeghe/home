import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/pc_bridge.dart';

void main() {
  test('le pont n\'est valide qu\'avec une adresse privée, un bon port et un jeton', () {
    const vGood = PcBridge(host: '192.168.1.20', port: 8765, token: 'abcdefgh');

    expect(vGood.isValid, isTrue);
    expect(vGood.copyWith(host: '8.8.8.8').isValid, isFalse);
    expect(vGood.copyWith(host: 'exemple.fr').isValid, isFalse);
    expect(vGood.copyWith(port: 80).isValid, isFalse);
    expect(vGood.copyWith(port: 70000).isValid, isFalse);
    expect(vGood.copyWith(token: 'court').isValid, isFalse);
    expect(const PcBridge().isValid, isFalse);
  });

  test('le fichier se relit tel qu\'il a été écrit, un fichier abîmé donne un pont vide', () {
    const vBridge = PcBridge(host: '10.0.0.5', port: 9000, token: 'jeton-secret');

    final vBack = parsePcBridge(pcBridgeJson(vBridge));
    expect((vBack.host, vBack.port, vBack.token), ('10.0.0.5', 9000, 'jeton-secret'));
    expect(parsePcBridge('pas du json').host, isEmpty);
    expect(parsePcBridge('[1]').host, isEmpty);
    expect(parsePcBridge('{"host": 3, "port": "x", "token": 1}').port, defaultBridgePort);
  });

  test('le nom du fichier déposé porte la date et l\'heure', () {
    expect(bridgeFileName(DateTime(2026, 12, 5, 9, 4, 7)), 'home-rapport-20261205-090407.txt');
  });

  test('l\'envoi de nuit se relit, et n\'est écrit que lorsqu\'il est choisi', () {
    const vOn = PcBridge(host: '10.0.0.5', port: 9000, token: 'jeton-secret', nightly: true);

    expect(parsePcBridge(pcBridgeJson(vOn)).nightly, isTrue);
    expect(pcBridgeJson(vOn.copyWith(nightly: false)), isNot(contains('nightly')));
    expect(parsePcBridge('{"host": "10.0.0.5", "nightly": "oui"}').nightly, isFalse);
  });

  test('l\'envoi de nuit part une fois par jour, à partir de 3 h', () {
    final vLast = DateTime(2026, 12, 5, 3, 10);

    expect(nightlyDue(DateTime(2026, 12, 5, 2, 59), null), isFalse);
    expect(nightlyDue(DateTime(2026, 12, 5, 3), null), isTrue);
    expect(nightlyDue(DateTime(2026, 12, 5, 20), vLast), isFalse);
    expect(nightlyDue(DateTime(2026, 12, 6, 2), vLast), isFalse);
    expect(nightlyDue(DateTime(2026, 12, 6, 3), vLast), isTrue);
  });
}
