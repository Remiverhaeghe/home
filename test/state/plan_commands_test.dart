import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/ac_units.dart';
import 'package:home/logic/house_plan.dart';
import 'package:home/logic/plan_devices.dart';
import 'package:home/logic/plan_scenes.dart';
import 'package:home/logic/relay.dart';
import 'package:home/state/ac_controller.dart';
import 'package:home/state/plan_devices.dart';
import 'package:home/state/relay_controller.dart';
import 'package:home/storage/ac_store.dart';
import 'package:home/storage/relay_store.dart';

import '../support/fake_daikin.dart';
import '../support/fake_relay.dart';

void main() {
  const vClim = PlanDeviceInfo(
    kind: PlanDeviceKind.clim,
    ref: '10.0.0.5',
    name: 'Clim',
    on: true,
    target: 22,
  );
  const vButton = PlanDeviceInfo(kind: PlanDeviceKind.relay, ref: 'Velux', name: 'Velux');

  test('sans contrôleur, rien ne se commande', () async {
    const vNone = PlanCommands();

    expect(vNone.canPower(vClim), isFalse);
    expect(vNone.canSetpoint(vClim), isFalse);
    expect(vNone.canPress(vButton), isFalse);
    expect(await vNone.power(vButton, on: true), isFalse);
    expect(await vNone.setpoint(vButton, 21), isFalse);
  });

  test('une clim locale se règle par son contrôleur, un état inconnu ne se commande pas', () async {
    final vDaikin = FakeDaikinLink()
      ..names['10.0.0.5'] = 'Clim'
      ..states['10.0.0.5'] = FakeDaikinLink.coolingAt22();
    final vAc = AcController(
      MemoryAcStore([const AcUnit(name: 'Clim', host: '10.0.0.5')]),
      vDaikin,
    );
    await vAc.load();
    await vAc.refresh();
    final vCommands = PlanCommands(ac: vAc);

    expect(vCommands.canPower(vClim), isTrue);
    expect(vCommands.canSetpoint(vClim), isTrue);
    expect(vCommands.stepOf(vClim), 0.5);
    expect(
      vCommands.canPower(
        const PlanDeviceInfo(kind: PlanDeviceKind.clim, ref: '10.0.0.5', name: 'Clim'),
      ),
      isFalse,
    );
    expect(await vCommands.setpoint(vClim, 23), isTrue);
    expect(vDaikin.written.last.$2.setpointDegrees, 23);
    expect(await vCommands.power(vClim, on: false), isTrue);
    expect(vDaikin.written.last.$2.power, isFalse);
  });

  test('un relais s\'actionne, un bouton inconnu ne se commande pas', () async {
    final vLink = FakeRelayLink();
    final vRelays = RelayController(
      MemoryRelayStore([const RelayButton(name: 'Velux', host: '10.0.0.9', kind: RelayKind.velux)]),
      vLink,
    );
    await vRelays.load();
    final vCommands = PlanCommands(relays: vRelays);

    expect(vCommands.canPress(vButton), isTrue);
    expect(
      vCommands.canPress(
        const PlanDeviceInfo(kind: PlanDeviceKind.relay, ref: 'Autre', name: 'Autre'),
      ),
      isFalse,
    );
    expect(await vCommands.press(vButton), PressResult.sent);
    expect(vLink.pulses, hasLength(1));
  });

  test('un ordre de groupe compte les appareils qui n\'ont pas répondu', () async {
    final vDaikin = FakeDaikinLink()
      ..names['10.0.0.5'] = 'Clim'
      ..states['10.0.0.5'] = FakeDaikinLink.coolingAt22();
    final vAc = AcController(
      MemoryAcStore([const AcUnit(name: 'Clim', host: '10.0.0.5')]),
      vDaikin,
    );
    await vAc.load();
    await vAc.refresh();
    final vCommands = PlanCommands(ac: vAc);

    expect(await vCommands.powerAll([vClim], on: false), 0);
    expect(await vCommands.setpointAll([vClim, vButton], 24), 0);
    vDaikin.refuseWrites = true;
    expect(await vCommands.powerAll([vClim], on: true), 1);
    expect(await vCommands.setpointAll([vClim], 20), 1);
  });

  test('allumer d\'un geste met en marche puis règle la consigne, un refus se voit', () async {
    final vDaikin = FakeDaikinLink()
      ..names['10.0.0.5'] = 'Clim'
      ..states['10.0.0.5'] = FakeDaikinLink.coolingAt22();
    final vAc = AcController(
      MemoryAcStore([const AcUnit(name: 'Clim', host: '10.0.0.5')]),
      vDaikin,
    );
    await vAc.load();
    await vAc.refresh();
    final vCommands = PlanCommands(ac: vAc);

    expect(await vCommands.turnOn(vClim, 21), isTrue);
    expect(vDaikin.written.last.$2.power, isTrue);
    expect(vDaikin.written.last.$2.setpointDegrees, 21);
    vDaikin.refuseWrites = true;
    expect(await vCommands.turnOn(vClim, 21), isFalse);
    expect(await const PlanCommands().turnOn(vButton, 21), isFalse);
  });

  test('une scène qui allume met les clims en marche puis règle la consigne', () async {
    final vDaikin = FakeDaikinLink()
      ..names['10.0.0.5'] = 'Clim'
      ..states['10.0.0.5'] = FakeDaikinLink.coolingAt22();
    final vAc = AcController(
      MemoryAcStore([const AcUnit(name: 'Clim', host: '10.0.0.5')]),
      vDaikin,
    );
    await vAc.load();
    await vAc.refresh();
    final vCommands = PlanCommands(ac: vAc);

    final vFailed = await runScene(vCommands, const [
      vClim,
      vButton,
    ], const PlanScene(name: 'Confort', on: true, setpoint: 23));

    expect(vFailed, 0);
    expect(vDaikin.written.last.$2.power, isTrue);
    expect(vDaikin.written.last.$2.setpointDegrees, 23);
  });

  test('une scène qui éteint arrête les appareils en marche, sans toucher aux boutons', () async {
    final vDaikin = FakeDaikinLink()
      ..names['10.0.0.5'] = 'Clim'
      ..states['10.0.0.5'] = FakeDaikinLink.coolingAt22();
    final vAc = AcController(
      MemoryAcStore([const AcUnit(name: 'Clim', host: '10.0.0.5')]),
      vDaikin,
    );
    await vAc.load();
    await vAc.refresh();
    final vCommands = PlanCommands(ac: vAc);

    final vFailed = await runScene(vCommands, const [
      vClim,
      vButton,
    ], const PlanScene(name: 'Nuit', on: false));

    expect(vFailed, 0);
    expect(vDaikin.written, hasLength(1));
    expect(vDaikin.written.last.$2.power, isFalse);
  });
}
