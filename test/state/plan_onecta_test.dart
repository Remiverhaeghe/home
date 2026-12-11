import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/command_history.dart';
import 'package:home/logic/onecta.dart';
import 'package:home/logic/onecta_account.dart';
import 'package:home/logic/comfort.dart';
import 'package:home/logic/plan.dart';
import 'package:home/logic/probes.dart';
import 'package:home/net/onecta_link.dart';
import 'package:home/state/ac_controller.dart';
import 'package:home/state/command_log.dart';
import 'package:home/state/onecta_controller.dart';
import 'package:home/state/plan_controller.dart';
import 'package:home/state/sensors_controller.dart';
import 'package:home/storage/ac_store.dart';
import 'package:home/storage/command_store.dart';
import 'package:home/storage/onecta_store.dart';
import 'package:home/storage/pause_store.dart';
import 'package:home/storage/plan_store.dart';
import 'package:home/storage/probe_store.dart';
import 'package:home/storage/sensor_store.dart';

import '../support/fake_daikin.dart';

final _now = DateTime(2026, 12, 7, 14);

const _clim = OnectaClim(
  deviceId: 'd',
  embeddedId: 'c',
  name: 'Salon',
  on: false,
  mode: OnectaMode.heating,
  setpoint: 20,
);

class _Link implements OnectaLink {
  final sent = <String>[];

  @override
  Future<OnectaTokens> exchangeCode(OnectaCredentials pCredentials, String pCode) async =>
      OnectaTokens(access: 'a', refresh: 'r', expiresAt: _now.add(const Duration(hours: 1)));

  @override
  Future<OnectaTokens> refresh(OnectaCredentials pCredentials, String pRefreshToken) =>
      exchangeCode(pCredentials, '');

  @override
  Future<List<OnectaClim>> devices(String pAccessToken) async => const [_clim];

  @override
  Future<void> send(String pAccessToken, OnectaClim pClim, OnectaCommand pCommand) async =>
      sent.add('${pCommand.characteristic}:${pCommand.body['value']}');
}

void main() {
  late _Link vLink;
  late OnectaController vOnecta;
  late PlanController vPlan;
  late MemoryProbeStore vProbes;
  late MemoryPauseStore vPause;

  setUp(() async {
    vLink = _Link();
    vOnecta = OnectaController(
      MemoryOnectaStore(
        OnectaData(
          credentials: const OnectaCredentials(clientId: 'i', clientSecret: 's'),
          tokens: OnectaTokens(
            access: 'a',
            refresh: 'r',
            expiresAt: _now.add(const Duration(hours: 1)),
          ),
          clims: const [_clim],
        ),
      ),
      vLink,
      clock: () => _now,
    );
    await vOnecta.load();
    vPlan = PlanController(
      MemoryPlanStore(),
      AcController(MemoryAcStore(), FakeDaikinLink()),
      SensorsController(MemorySensorStore()),
      pauseStore: vPause = MemoryPauseStore(),
    );
    vProbes = MemoryProbeStore(
      ProbeLog({
        onectaProbeId(_clim.key): [
          ProbeReading(at: _now.subtract(const Duration(minutes: 5)), temp: 18),
        ],
      }),
    );
  });

  test('sans pièce réglée, aucune commande ne part', () async {
    expect(await vPlan.tickOnecta(_now, vOnecta, vProbes), 0);
    expect(vLink.sent, isEmpty);
  });

  test(
    'avec une pièce, la clim est allumée, puis le plan attend l\'écart avant de recommencer',
    () async {
      await vPlan.setRoom(
        Room(acHost: onectaProbeId(_clim.key), targets: const RoomTargets(eco: 20)),
      );

      expect(await vPlan.tickOnecta(_now, vOnecta, vProbes), greaterThan(0));
      expect(vLink.sent, contains(startsWith('onOffMode:')));

      final vBefore = vLink.sent.length;
      await vPlan.tickOnecta(_now.add(const Duration(minutes: 1)), vOnecta, vProbes);
      expect(vLink.sent.length, vBefore);
    },
  );

  test(
    'une clim réglée à la main il y a moins de trois heures n\'est pas commandée par le plan',
    () async {
      final vHistory = MemoryCommandStore([
        CommandEntry(
          at: _now.subtract(const Duration(minutes: 20)),
          kind: CommandKind.ac,
          text: 'clim Salon : arrêt',
        ),
      ]);
      final vHeld = OnectaController(
        MemoryOnectaStore(
          OnectaData(
            credentials: const OnectaCredentials(clientId: 'i', clientSecret: 's'),
            tokens: OnectaTokens(
              access: 'a',
              refresh: 'r',
              expiresAt: _now.add(const Duration(hours: 1)),
            ),
            clims: const [_clim],
          ),
        ),
        vLink,
        clock: () => _now,
        commands: CommandLog(vHistory),
      );
      await vHeld.load();
      await vPlan.setRoom(
        Room(acHost: onectaProbeId(_clim.key), targets: const RoomTargets(eco: 20)),
      );

      expect(await vPlan.tickOnecta(_now, vHeld, vProbes), 0);
      expect(vLink.sent, isEmpty);

      final vLater = _now.add(const Duration(hours: 3));
      final vProbesLater = MemoryProbeStore(
        ProbeLog({
          onectaProbeId(_clim.key): [
            ProbeReading(at: vLater.subtract(const Duration(minutes: 5)), temp: 18),
          ],
        }),
      );

      expect(await vPlan.tickOnecta(vLater, vHeld, vProbesLater), greaterThan(0));
    },
  );

  test('les commandes du plan notent pourquoi elles partent', () async {
    final vHistory = MemoryCommandStore();
    final vLogged = OnectaController(
      MemoryOnectaStore(
        OnectaData(
          credentials: const OnectaCredentials(clientId: 'i', clientSecret: 's'),
          tokens: OnectaTokens(
            access: 'a',
            refresh: 'r',
            expiresAt: _now.add(const Duration(hours: 1)),
          ),
          clims: const [_clim],
        ),
      ),
      vLink,
      clock: () => _now,
      commands: CommandLog(vHistory),
    );
    await vLogged.load();
    await vPlan.setRoom(
      Room(acHost: onectaProbeId(_clim.key), targets: const RoomTargets(eco: 20)),
    );

    await vPlan.tickOnecta(_now, vLogged, vProbes);

    expect(vHistory.saved, isNotEmpty);
    expect(
      vHistory.saved.map((pEntry) => pEntry.text),
      everyElement(
        contains(
          '(plan : confort, pièce à 18,0 °C (sonde de la clim), cible 20,0 °C ; '
          'planning éco, jour normal)',
        ),
      ),
    );
  });

  test('compte non connecté : rien', () async {
    final vOff = OnectaController(MemoryOnectaStore(), vLink, clock: () => _now);
    await vOff.load();
    await vPlan.setRoom(
      Room(acHost: onectaProbeId(_clim.key), targets: const RoomTargets(eco: 20)),
    );

    expect(await vPlan.tickOnecta(_now, vOff, vProbes), 0);
  });

  test('en pause, le plan ne commande rien ; la pause finie, il reprend', () async {
    await vPlan.setRoom(
      Room(acHost: onectaProbeId(_clim.key), targets: const RoomTargets(eco: 20)),
    );
    await vPlan.pausePlan(_now.add(const Duration(hours: 3)));

    expect(vPlan.isPaused(_now), isTrue);
    expect(await vPlan.tickOnecta(_now, vOnecta, vProbes), 0);
    expect(vLink.sent, isEmpty);

    final vAfter = _now.add(const Duration(hours: 3, minutes: 1));
    expect(vPlan.isPaused(vAfter), isFalse);
  });

  test('la pause écrite par le service est relue au tour suivant', () async {
    await vPlan.setRoom(
      Room(acHost: onectaProbeId(_clim.key), targets: const RoomTargets(eco: 20)),
    );
    vPause.saved = _now.add(const Duration(hours: 8));

    expect(await vPlan.tickOnecta(_now, vOnecta, vProbes), 0);

    await vPlan.resumePlan();
    expect(vPause.saved, isNull);
    expect(await vPlan.tickOnecta(_now, vOnecta, vProbes), greaterThan(0));
  });
}
