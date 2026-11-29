import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/app_lock.dart';
import 'package:home/logic/daikin.dart';
import 'package:home/logic/pellet.dart';
import 'package:home/logic/relay.dart';
import 'package:home/state/ac_controller.dart';
import 'package:home/state/pellet_controller.dart';
import 'package:home/storage/ac_store.dart';
import 'package:home/storage/pellet_store.dart';
import 'package:home/state/access_controls.dart';
import 'package:home/state/relay_controller.dart';
import 'package:home/storage/lock_store.dart';
import 'package:home/storage/relay_store.dart';

import '../support/fake_daikin.dart';
import '../support/fake_pellet.dart';
import '../support/fake_relay.dart';

void main() {
  var vNow = DateTime(2026, 11, 29, 12);
  late MemoryLockStore vStore;
  late AppLockController vLock;

  setUp(() async {
    vNow = DateTime(2026, 11, 29, 12);
    vStore = MemoryLockStore();
    vLock = AppLockController(vStore, clock: () => vNow, random: Random(7));
    await vLock.load();
  });

  test('sans code, l\'appli n\'est jamais verrouillée', () {
    vLock.lockNow();

    expect(vLock.enabled, isFalse);
    expect(vLock.locked, isFalse);
  });

  test('régler un code garde l\'empreinte, jamais le code, et refuse un code invalide', () async {
    expect(await vLock.setPin('12'), isFalse);
    expect(vLock.enabled, isFalse);

    expect(await vLock.setPin('2468'), isTrue);

    expect(vLock.enabled, isTrue);
    expect(vLock.locked, isFalse);
    expect(vStore.saved!.hash, isNot(contains('2468')));
  });

  test('au démarrage avec un code, l\'appli est verrouillée ; le bon code l\'ouvre', () async {
    await vLock.setPin('2468');
    final vRestart = AppLockController(vStore, clock: () => vNow);
    await vRestart.load();

    expect(vRestart.locked, isTrue);
    expect(await vRestart.unlock('0000'), UnlockResult.wrong);
    expect(vRestart.locked, isTrue);
    expect(await vRestart.unlock('2468'), UnlockResult.ok);
    expect(vRestart.locked, isFalse);
  });

  test('trois échecs puis une attente qui double, comptée sur l\'horloge', () async {
    await vLock.setPin('2468');
    vLock.lockNow();

    for (var vTry = 0; vTry < 3; vTry++) {
      expect(await vLock.unlock('0000'), UnlockResult.wrong);
    }
    expect(vLock.waitLeft, const Duration(seconds: 30));
    expect(await vLock.unlock('2468'), UnlockResult.waiting);
    expect(vLock.locked, isTrue);

    vNow = vNow.add(const Duration(seconds: 31));
    expect(vLock.waitLeft, Duration.zero);
    expect(await vLock.unlock('0000'), UnlockResult.wrong);
    expect(vLock.waitLeft, const Duration(seconds: 60));

    vNow = vNow.add(const Duration(seconds: 61));
    expect(await vLock.unlock('2468'), UnlockResult.ok);
    expect(vStore.saved!.failures, 0);
  });

  test('retirer le code demande le bon code', () async {
    await vLock.setPin('2468');

    expect(await vLock.removePin('1111'), UnlockResult.wrong);
    expect(vLock.enabled, isTrue);
    expect(await vLock.removePin('2468'), UnlockResult.ok);
    expect(vLock.enabled, isFalse);
    expect(vStore.saved, isNull);
  });

  test('le retour au premier plan reverrouille après 30 secondes, pas avant', () async {
    await vLock.setPin('2468');

    vLock.paused();
    vNow = vNow.add(const Duration(seconds: 10));
    vLock.resumed();
    expect(vLock.locked, isFalse);

    vLock.paused();
    vNow = vNow.add(relockAfter);
    vLock.resumed();
    expect(vLock.locked, isTrue);

    vLock.resumed();
    expect(vLock.locked, isTrue);
  });

  test('la lecture seule se range et se relit', () async {
    final vStoreRo = MemoryReadOnlyStore();
    final vReadOnly = ReadOnlyController(vStoreRo);

    await vReadOnly.set(pOn: true);

    expect(vStoreRo.on, isTrue);
    final vReloaded = ReadOnlyController(vStoreRo);
    await vReloaded.load();
    expect(vReloaded.on, isTrue);
  });

  test('en lecture seule, un relais n\'envoie rien', () async {
    final vReadOnly = ReadOnlyController(MemoryReadOnlyStore(on: true));
    await vReadOnly.load();
    final vLink = FakeRelayLink();
    const vGarage = RelayButton(name: 'Garage', host: '192.168.1.40', kind: RelayKind.garage);
    final vController = RelayController(MemoryRelayStore(), vLink, readOnly: vReadOnly);

    expect(await vController.press(vGarage), PressResult.readOnly);
    expect(vLink.pulses, isEmpty);

    await vReadOnly.set(pOn: false);
    expect(await vController.press(vGarage), PressResult.sent);
  });

  test(
    'en lecture seule, la clim refuse les commandes manuelles mais pas celles du plan',
    () async {
      const vHost = '192.168.1.20';
      final vReadOnly = ReadOnlyController(MemoryReadOnlyStore(on: true));
      await vReadOnly.load();
      final vLink = FakeDaikinLink()
        ..names[vHost] = 'Salon'
        ..states[vHost] = FakeDaikinLink.coolingAt22();
      final vAc = AcController(MemoryAcStore(), vLink, readOnly: vReadOnly);
      await vAc.add(vHost);

      expect(await vAc.setPower(vHost, pOn: false), isFalse);
      expect(await vAc.setMode(vHost, DaikinMode.heat), isFalse);
      expect(await vAc.setSetpoint(vHost, 25), isFalse);
      expect(vLink.written, isEmpty);

      final vControl = vAc.statusOf(vHost)!.state!.control;
      expect(await vAc.apply(vHost, vControl.copyWith(power: false)), isTrue);
      expect(vLink.written, hasLength(1));
    },
  );

  test(
    'en lecture seule, le poêle ne s\'allume pas et garde sa consigne, mais s\'éteint',
    () async {
      final vReadOnly = ReadOnlyController(MemoryReadOnlyStore(on: true));
      await vReadOnly.load();
      final vLink = FakePelletLink();
      const vStove = PelletStove(name: 'Poêle', host: '192.168.1.60', serial: 's', password: 'p');
      final vPellet = PelletController(MemoryPelletStore(vStove), vLink, readOnly: vReadOnly);
      await vPellet.load();

      expect(await vPellet.setPower(pOn: true), PelletResult.refused);
      expect(await vPellet.setTarget(22), PelletResult.refused);
      expect(vLink.powers, isEmpty);
      expect(vLink.targets, isEmpty);

      expect(await vPellet.setPower(pOn: false), PelletResult.done);
      expect(vLink.powers, [false]);
    },
  );
}
