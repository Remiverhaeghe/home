import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/host_mask.dart';
import 'package:home/net/local_network.dart';
import 'package:home/state/ac_controller.dart';
import 'package:home/storage/ac_store.dart';
import 'package:home/storage/detail_log.dart';

import '../support/fake_daikin.dart';

void main() {
  const vHost = '192.168.1.20';

  test('l\'adresse du journal garde le type de réseau et la fin, pas le troisième nombre', () {
    expect(maskHost('192.168.1.20'), '192.168.x.20');
    expect(maskHost('10.0.4.7'), '10.0.x.7');
    expect(maskHost('pas une adresse'), '?');
  });

  test('un refus d\'Android se reconnaît à son code, un autre échec garde le sien', () {
    final vDenied = const SocketException(
      'Connection failed',
      osError: const OSError('Operation not permitted', 1),
    );
    final vRefused = const SocketException(
      'Connection failed',
      osError: const OSError('Connection refused', 111),
    );

    expect(socketProblem(vDenied), 'permission refusée par Android (code 1)');
    expect(socketProblem(vRefused), 'injoignable (Connection refused, code 111)');
    expect(socketProblem(const SocketException('sans code')), 'injoignable (sans code)');
  });

  group('journal des climatisations', () {
    late FakeDaikinLink vLink;
    late MemoryDetailLog vDetail;
    late AcController vController;

    setUp(() {
      vLink = FakeDaikinLink()
        ..names[vHost] = 'Salon'
        ..states[vHost] = FakeDaikinLink.coolingAt22();
      vDetail = MemoryDetailLog(on: true);
      vController = AcController(MemoryAcStore(), vLink, detail: vDetail);
    });

    test('un ajout réussi est noté sans l\'adresse complète', () async {
      await vController.add(vHost);

      expect(vDetail.text, contains('[clim] ajout de 192.168.x.20 : module « Salon » ajouté'));
      expect(vDetail.text, isNot(contains(vHost)));
    });

    test('un module injoignable laisse le motif dans le journal', () async {
      vLink.unreachable.add(vHost);

      final vProblem = await vController.add(vHost);

      expect(vProblem, AddProblem.unreachable);
      expect(vDetail.text, contains('ajout de 192.168.x.20 refusé : injoignable'));
    });

    test('une adresse hors du réseau de la maison est refusée et notée', () async {
      await vController.add('8.8.8.8');

      expect(vDetail.text, contains('ajout refusé : adresse hors du réseau de la maison'));
    });

    test('l\'essai d\'un module dit ce qui répond et ce qui échoue', () async {
      vLink.unreachable.add(vHost);

      await vController.probe(vHost);

      expect(vDetail.text, contains('essai 192.168.x.20 : identité injoignable, état injoignable'));
    });
  });
}
