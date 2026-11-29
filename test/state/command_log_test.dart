import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/command_history.dart';
import 'package:home/logic/pellet.dart';
import 'package:home/logic/relay.dart';
import 'package:home/state/ac_controller.dart';
import 'package:home/state/command_log.dart';
import 'package:home/state/pellet_controller.dart';
import 'package:home/state/relay_controller.dart';
import 'package:home/storage/ac_store.dart';
import 'package:home/storage/command_store.dart';
import 'package:home/storage/pellet_store.dart';
import 'package:home/storage/relay_store.dart';

import '../support/fake_daikin.dart';
import '../support/fake_pellet.dart';
import '../support/fake_relay.dart';

void main() {
  const vHost = '192.168.1.20';
  final vNow = DateTime(2026, 11, 29, 9);
  late MemoryCommandStore vStore;
  late CommandLog vLog;

  setUp(() {
    vStore = MemoryCommandStore();
    vLog = CommandLog(vStore, clock: () => vNow);
  });

  test('une commande notée est rangée dans le fichier, avec l\'heure', () async {
    await vLog.add(CommandKind.relay, 'relais « Garage » : impulsion');

    expect(vLog.history.single.at, vNow);
    expect(vStore.saved.single.text, contains('Garage'));
  });

  test('un ajout garde ce qu\'un autre processus a écrit entre-temps', () async {
    await vLog.load();
    vStore.saved = [
      CommandEntry(at: DateTime(2026, 11, 28), kind: CommandKind.ac, text: 'écrit par le service'),
    ];

    await vLog.add(CommandKind.stove, 'poêle : marche');

    expect(vLog.history.map((pEntry) => pEntry.text), ['poêle : marche', 'écrit par le service']);
  });

  test('un fichier qui échoue ne bloque pas la commande', () async {
    final vBroken = CommandLog(_BrokenStore());

    await vBroken.add(CommandKind.ac, 'clim : marche');

    expect(vBroken.history, isEmpty);
  });

  test('un appui de relais abouti est noté, un échec non', () async {
    final vLink = FakeRelayLink();
    final vRelays = RelayController(MemoryRelayStore(), vLink, commands: vLog);
    const vGarage = RelayButton(name: 'Garage', host: vHost, kind: RelayKind.garage);

    vLink.fail = true;
    await vRelays.press(vGarage);
    expect(vLog.history, isEmpty);

    vLink.fail = false;
    await vRelays.press(vGarage);

    expect(vLog.history.single.kind, CommandKind.relay);
    expect(vLog.history.single.text, contains('Garage'));
  });

  test('une commande de clim est notée à la main, ou du plan quand le plan l\'applique', () async {
    final vLink = FakeDaikinLink()
      ..names[vHost] = 'Salon'
      ..states[vHost] = FakeDaikinLink.coolingAt22();
    final vAc = AcController(MemoryAcStore(), vLink, commands: vLog);
    await vAc.add(vHost);

    await vAc.setSetpoint(vHost, 24);
    final vControl = vAc.controls[vHost]!.withSetpoint(19)!;
    await vAc.apply(vHost, vControl);

    expect(vLog.history, hasLength(2));
    expect(vLog.history.last.source, CommandSource.manual);
    expect(vLog.history.last.text, contains('consigne 24,0 °C'));
    expect(vLog.history.first.source, CommandSource.plan);
    expect(vLog.history.first.text, contains('consigne 19,0 °C'));
    // L'adresse est masquée dans l'historique
    expect(vLog.history.first.text, isNot(contains(vHost)));
  });

  test('la marche du poêle est notée, sans le mot de passe', () async {
    const vStove = PelletStove(
      name: 'Poêle',
      host: '192.168.1.5',
      serial: 's',
      password: 'secret-fictif',
    );
    final vPellet = PelletController(
      MemoryPelletStore(vStove),
      FakePelletLink(),
      commands: vLog,
    );
    await vPellet.load();

    await vPellet.setPower(pOn: true);

    expect(vLog.history.single.kind, CommandKind.stove);
    expect(vLog.history.single.text, contains('marche'));
    expect(vLog.history.single.text, isNot(contains('secret-fictif')));
  });
}

class _BrokenStore implements CommandStore {
  @override
  Future<List<CommandEntry>> load() async => throw const FormatException('abîmé');

  @override
  Future<void> save(List<CommandEntry> pHistory) async => throw const FormatException('abîmé');
}
