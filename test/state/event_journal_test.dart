import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/ac_units.dart';
import 'package:home/logic/journal_filter.dart';
import 'package:home/logic/pellet.dart';
import 'package:home/logic/relay.dart';
import 'package:home/state/ac_controller.dart';
import 'package:home/state/pellet_controller.dart';
import 'package:home/state/relay_controller.dart';
import 'package:home/storage/ac_store.dart';
import 'package:home/storage/detail_log.dart';
import 'package:home/storage/pellet_store.dart';
import 'package:home/storage/relay_store.dart';

import '../support/fake_daikin.dart';
import '../support/fake_pellet.dart';
import '../support/fake_relay.dart';

const _stove = PelletStove(name: 'Poêle', host: '192.168.1.60', serial: 'S', password: 'P');
const _garage = RelayButton(name: 'Garage', host: '192.168.1.40', kind: RelayKind.garage);

void main() {
  late MemoryDetailLog vJournal;

  setUp(() => vJournal = MemoryDetailLog(on: true));

  List<String> events() => [
    for (final vEntry in parseJournal(vJournal.text))
      if (vEntry.topic == 'evenement') vEntry.message,
  ];

  group('clim', () {
    late FakeDaikinLink vLink;
    late AcController vAc;

    setUp(() async {
      vLink = FakeDaikinLink()
        ..names['192.168.1.20'] = 'Salon'
        ..states['192.168.1.20'] = FakeDaikinLink.coolingAt22();
      vAc = AcController(
        MemoryAcStore([const AcUnit(name: 'Salon', host: '192.168.1.20')]),
        vLink,
        detail: vJournal,
      );
      await vAc.load();
      await vAc.refresh();
    });

    test('une commande qui aboutit est notée, sans nom de pièce ni adresse entière', () async {
      await vAc.setPower('192.168.1.20', pOn: false);
      await vAc.setSetpoint('192.168.1.20', 24);

      expect(events(), ['clim 192.168.x.20 : arrêt', 'clim 192.168.x.20 : consigne 24,0 °C']);
    });

    test('une commande refusée ne laisse pas d\'événement', () async {
      vLink.refuseWrites = true;

      await vAc.setPower('192.168.1.20', pOn: false);

      expect(events(), isEmpty);
    });

    test('des réglages identiques ne laissent pas d\'événement', () async {
      await vAc.setPower('192.168.1.20', pOn: true);

      expect(events(), isEmpty);
    });
  });

  group('poêle', () {
    late FakePelletLink vLink;
    late PelletController vPellet;

    setUp(() async {
      vLink = FakePelletLink();
      vPellet = PelletController(MemoryPelletStore(_stove), vLink, detail: vJournal);
      await vPellet.load();
    });

    test('marche, arrêt et consigne sont notés', () async {
      await vPellet.setPower(pOn: true);
      await vPellet.setTarget(21);
      await vPellet.setPower(pOn: false);

      expect(events(), [
        'poêle 192.168.x.60 : marche',
        'poêle 192.168.x.60 : consigne 21,0 °C',
        'poêle 192.168.x.60 : arrêt',
      ]);
    });

    test('une panne ne laisse pas d\'événement', () async {
      vLink.fail = true;

      await vPellet.setPower(pOn: true);

      expect(events(), isEmpty);
    });
  });

  group('relais', () {
    test('une impulsion envoyée est notée avec le nom du bouton', () async {
      final vRelays = RelayController(
        MemoryRelayStore([_garage]),
        FakeRelayLink(),
        detail: vJournal,
      );
      await vRelays.load();

      await vRelays.press(_garage);

      expect(events(), ['relais « Garage » : impulsion']);
    });

    test('un second appui trop proche, refusé par le délai de garde, n\'est pas noté', () async {
      final vRelays = RelayController(
        MemoryRelayStore([_garage]),
        FakeRelayLink(),
        detail: vJournal,
      );
      await vRelays.load();
      await vRelays.press(_garage);

      final vSecond = await vRelays.press(_garage);

      expect(vSecond, PressResult.tooSoon);
      expect(events(), hasLength(1));
    });

    test('un relais en panne n\'est pas noté', () async {
      final vLink = FakeRelayLink()..fail = true;
      final vRelays = RelayController(MemoryRelayStore([_garage]), vLink, detail: vJournal);
      await vRelays.load();

      final vResult = await vRelays.press(_garage);

      expect(vResult, PressResult.failed);
      expect(events(), isEmpty);
    });
  });

  test('journal éteint, rien n\'est noté et la commande aboutit quand même', () async {
    vJournal.on = false;
    final vPellet = PelletController(MemoryPelletStore(_stove), FakePelletLink(), detail: vJournal);
    await vPellet.load();

    await vPellet.setPower(pOn: true);

    expect(vJournal.text, isEmpty);
    expect(vPellet.state?.isOn, isTrue);
  });
}
