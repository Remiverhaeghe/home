import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/ac_units.dart';
import 'package:home/logic/onecta.dart';
import 'package:home/logic/pellet.dart';
import 'package:home/logic/probes.dart';
import 'package:home/state/ac_controller.dart';
import 'package:home/state/pellet_controller.dart';
import 'package:home/state/probe_recorder.dart';
import 'package:home/storage/ac_store.dart';
import 'package:home/storage/pellet_store.dart';
import 'package:home/storage/probe_store.dart';

import '../support/fake_daikin.dart';
import '../support/fake_pellet.dart';

void main() {
  final vNow = DateTime(2026, 12, 7, 20);
  const vHost = '192.168.1.20';

  test('la température de la clim et celle du poêle entrent dans le journal', () async {
    final vLink = FakeDaikinLink()..states[vHost] = FakeDaikinLink.coolingAt22();
    final vAc = AcController(MemoryAcStore([const AcUnit(name: 'Salon', host: vHost)]), vLink);
    await vAc.load();
    await vAc.refresh();
    final vPellet = PelletController(
      MemoryPelletStore(
        const PelletStove(name: 'Poêle', host: '192.168.1.60', serial: '1', password: 'abcd1234'),
      ),
      FakePelletLink(),
    );
    await vPellet.load();
    await vPellet.refresh();
    final vStore = MemoryProbeStore();

    final vAdded = await recordProbes(pStore: vStore, pAc: vAc, pPellet: vPellet, pNow: vNow);

    expect(vAdded, 2);
    expect(vStore.saved.lastOf(acProbeId(vHost))!.temp, 23.5);
    expect(vStore.saved.lastOf(stoveProbeId)!.temp, 18.5);
    expect(await recordProbes(pStore: vStore, pAc: vAc, pPellet: vPellet, pNow: vNow), 0);
  });

  test('une clim injoignable n\'ajoute rien', () async {
    final vAc = AcController(
      MemoryAcStore([const AcUnit(name: 'Salon', host: vHost)]),
      FakeDaikinLink(),
    );
    await vAc.load();
    await vAc.refresh();
    final vStore = MemoryProbeStore();

    expect(await recordProbes(pStore: vStore, pAc: vAc, pNow: vNow), 0);
    expect(vStore.saved.series, isEmpty);
  });

  test('les clims du cloud entrent dans le journal, hors ligne et sans mesure exclues', () async {
    const vOk = OnectaClim(
      deviceId: 'd1',
      embeddedId: 'climateControl',
      name: 'Salon',
      on: true,
      roomTemp: 21.5,
    );
    const vOffline = OnectaClim(
      deviceId: 'd2',
      embeddedId: 'climateControl',
      name: 'Chambre',
      on: false,
      roomTemp: 19,
      online: false,
    );
    const vBlank = OnectaClim(
      deviceId: 'd3',
      embeddedId: 'climateControl',
      name: 'Bain',
      on: false,
    );
    final vStore = MemoryProbeStore();

    final vAdded = await recordOnectaProbes(
      pStore: vStore,
      pClims: const [vOk, vOffline, vBlank],
      pNow: vNow,
    );

    expect(vAdded, 1);
    expect(vStore.saved.lastOf(onectaProbeId(vOk.key))!.temp, 21.5);
    expect(vStore.saved.series, hasLength(1));
    expect(await recordOnectaProbes(pStore: vStore, pClims: const [vOk], pNow: vNow), 0);
  });
}
