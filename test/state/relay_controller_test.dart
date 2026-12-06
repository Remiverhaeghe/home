import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/alerts.dart';
import 'package:home/logic/relay.dart';
import 'package:home/logic/relay_state.dart';
import 'package:home/state/access_controls.dart';
import 'package:home/state/relay_controller.dart';
import 'package:home/storage/lock_store.dart';
import 'package:home/storage/relay_store.dart';

import '../support/fake_relay.dart';

void main() {
  const vGarage = RelayButton(name: 'Garage', host: '192.168.1.40', kind: RelayKind.garage);
  late FakeRelayLink vLink;
  late MemoryRelayStore vStore;
  late DateTime vNow;
  late RelayController vController;

  setUp(() {
    vLink = FakeRelayLink();
    vStore = MemoryRelayStore();
    vNow = DateTime(2026, 12, 1, 8);
    vController = RelayController(vStore, vLink, clock: () => vNow);
  });

  group('ajout', () {
    test('un bouton valide est rangé nettoyé et enregistré', () async {
      final vProblem = await vController.add(
        const RelayButton(name: ' Garage ', host: ' 192.168.1.40 ', pulseSeconds: 50),
      );

      expect(vProblem, isNull);
      expect(vController.buttons.single.name, 'Garage');
      expect(vController.buttons.single.host, '192.168.1.40');
      expect(vController.buttons.single.pulseSeconds, maxPulseSeconds);
      expect(vStore.saved, hasLength(1));
    });

    test('un nom vide est refusé', () async {
      expect(
        await vController.add(const RelayButton(name: '  ', host: '192.168.1.40')),
        RelayAddProblem.emptyName,
      );
      expect(vController.buttons, isEmpty);
    });

    test('une adresse hors de la maison est refusée', () async {
      expect(
        await vController.add(const RelayButton(name: 'Garage', host: '8.8.8.8')),
        RelayAddProblem.notPrivate,
      );
      expect(vStore.saved, isEmpty);
    });
  });

  test('load relit les boutons enregistrés', () async {
    vStore.saved = [vGarage];

    await vController.load();

    expect(vController.buttons.single.name, 'Garage');
  });

  group('appui', () {
    test('envoie l\'impulsion au boîtier', () async {
      expect(await vController.press(vGarage), PressResult.sent);
      expect(vLink.pulses.single.host, '192.168.1.40');
    });

    test('un second appui trop proche est ignoré, puis permis après le délai', () async {
      await vController.press(vGarage);
      vNow = vNow.add(pressLockout - const Duration(seconds: 1));

      expect(await vController.press(vGarage), PressResult.tooSoon);
      expect(vLink.pulses, hasLength(1));

      vNow = vNow.add(const Duration(seconds: 1));

      expect(await vController.press(vGarage), PressResult.sent);
      expect(vLink.pulses, hasLength(2));
    });

    test('un autre bouton n\'est pas bloqué', () async {
      await vController.press(vGarage);

      expect(
        await vController.press(const RelayButton(name: 'Velux', host: '192.168.1.41')),
        PressResult.sent,
      );
    });

    test('un boîtier muet : échec, et rien n\'est compté comme appui', () async {
      vLink.fail = true;

      expect(await vController.press(vGarage), PressResult.failed);

      vLink.fail = false;

      expect(await vController.press(vGarage), PressResult.sent);
    });
  });

  test('retirer un bouton l\'enlève de la liste et du fichier', () async {
    await vController.add(vGarage);
    final vAdded = vController.buttons.single;

    await vController.remove(vAdded);

    expect(vController.buttons, isEmpty);
    expect(vStore.saved, isEmpty);
  });

  group('position estimée', () {
    late MemoryRelayStateStore vStates;

    setUp(() {
      vStates = MemoryRelayStateStore();
      vController = RelayController(vStore, vLink, clock: () => vNow, stateStore: vStates);
    });

    test('sans confirmation, la position est inconnue', () async {
      await vController.press(vGarage);

      expect(vController.estimateOf(vGarage).position, RelayPosition.unknown);
    });

    test('confirmé fermé puis un appui : ouvert, et le fichier le garde', () async {
      await vController.confirm(vGarage, RelayPosition.closed);
      vNow = vNow.add(const Duration(minutes: 5));
      await vController.press(vGarage);

      final vEstimate = vController.estimateOf(vGarage);

      expect(vEstimate.position, RelayPosition.open);
      expect(vEstimate.confidence, RelayConfidence.estimated);
      expect(vStates.saved[vGarage.key]!.presses, hasLength(1));
      expect(vStates.saved[vGarage.key]!.confirmed!.position, RelayPosition.closed);
    });

    test('un appui refusé ou en échec ne change pas la position', () async {
      await vController.confirm(vGarage, RelayPosition.closed);
      vLink.fail = true;
      vNow = vNow.add(const Duration(minutes: 5));
      await vController.press(vGarage);

      expect(vController.estimateOf(vGarage).position, RelayPosition.closed);
    });

    test('load relit les positions enregistrées', () async {
      vStates.saved = {
        vGarage.key: RelayHistory(
          confirmed: RelayConfirmation(position: RelayPosition.open, at: vNow),
        ),
      };

      await vController.load();

      expect(vController.estimateOf(vGarage).position, RelayPosition.open);
      expect(vController.estimateOf(vGarage).confidence, RelayConfidence.confirmed);
    });

    test('retirer un bouton oublie sa position', () async {
      await vController.add(vGarage);
      await vController.confirm(vGarage, RelayPosition.closed);

      await vController.remove(vController.buttons.single);

      expect(vStates.saved, isEmpty);
    });

    test('deux boutons d\u2019une même ouverture partagent la position', () async {
      const vUp = RelayButton(
        name: 'Velux monter',
        host: '192.168.1.41',
        kind: RelayKind.velux,
        action: RelayAction.open,
        target: 'Velux salon',
      );
      const vDown = RelayButton(
        name: 'Velux descendre',
        host: '192.168.1.41',
        channel: 1,
        kind: RelayKind.velux,
        action: RelayAction.close,
        target: 'Velux salon',
      );

      await vController.press(vUp);

      expect(vController.estimateOf(vDown).position, RelayPosition.open);

      vNow = vNow.add(const Duration(minutes: 5));
      await vController.press(vDown);

      expect(vController.estimateOf(vUp).position, RelayPosition.closed);
      expect(vStates.saved.keys, ['ouverture:Velux salon']);
    });

    test('retirer un des deux boutons garde la position de l\u2019ouverture', () async {
      await vController.add(
        const RelayButton(
          name: 'Haut',
          host: '192.168.1.41',
          target: 'Velux',
          action: RelayAction.open,
        ),
      );
      await vController.add(
        const RelayButton(
          name: 'Bas',
          host: '192.168.1.41',
          channel: 1,
          target: 'Velux',
          action: RelayAction.close,
        ),
      );
      await vController.press(vController.buttons.first);

      await vController.remove(vController.buttons.last);

      expect(vStates.saved.keys, ['ouverture:Velux']);
    });

    test('l\'action du bouton est gardée à l\'ajout et pilote la position', () async {
      const vVelux = RelayButton(
        name: 'Velux',
        host: '192.168.1.41',
        kind: RelayKind.velux,
        action: RelayAction.open,
      );
      await vController.add(vVelux);

      expect(vController.buttons.single.action, RelayAction.open);

      await vController.press(vController.buttons.single);

      expect(vController.estimateOf(vVelux).position, RelayPosition.open);
    });
  });

  group('pendant une absence', () {
    const vVelux = RelayButton(
      name: 'Velux salon',
      host: '192.168.1.41',
      kind: RelayKind.velux,
      awayPolicy: RelayAwayPolicy.close,
    );

    Future<void> openedVelux() async {
      vStore.saved = [vVelux];
      await vController.load();
      await vController.confirm(vVelux, RelayPosition.open);
    }

    test('un Velux ouvert dont on veut la fermeture reçoit une impulsion', () async {
      await openedVelux();
      // L'appui doit être postérieur à la confirmation pour compter dans l'estimation
      vNow = vNow.add(const Duration(minutes: 10));

      final vAlerts = await vController.handleAway(pAway: true);

      expect(vAlerts, isEmpty);
      expect(vLink.pulses, hasLength(1));
      expect(vController.estimateOf(vVelux).position, RelayPosition.closed);
    });

    test('hors absence, aucune impulsion', () async {
      await openedVelux();

      await vController.handleAway(pAway: false);

      expect(vLink.pulses, isEmpty);
    });

    test('en lecture seule, rien ne part et l\'ouverture est signalée une seule fois', () async {
      await openedVelux();
      final vLock = ReadOnlyController(MemoryReadOnlyStore());
      await vLock.set(pOn: true);
      final vReadOnly = RelayController(vStore, vLink, clock: () => vNow, readOnly: vLock);
      await vReadOnly.load();
      await vReadOnly.confirm(vVelux, RelayPosition.open);

      final vFirst = await vReadOnly.handleAway(pAway: true);
      final vSecond = await vReadOnly.handleAway(pAway: true);

      expect(vLink.pulses, isEmpty);
      expect(vFirst.single.kind, AlertKind.relayOpenAway);
      expect(vFirst.single.sensorName, 'Velux salon');
      expect(vSecond, isEmpty);
    });
  });
}
