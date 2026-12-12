import 'dart:async';

import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/command_history.dart';
import 'package:home/logic/onecta.dart';
import 'package:home/logic/onecta_account.dart';
import 'package:home/logic/onecta_fan_controls.dart';
import 'package:home/net/onecta_link.dart';
import 'package:home/state/access_controls.dart';
import 'package:home/state/command_log.dart';
import 'package:home/state/onecta_controller.dart';
import 'package:home/storage/command_store.dart';
import 'package:home/storage/detail_log.dart';
import 'package:home/storage/lock_store.dart';
import 'package:home/storage/onecta_store.dart';

class _FakeLink implements OnectaLink {
  OnectaException? failure;
  var exchanges = 0;
  var refreshes = 0;
  var reads = 0;
  final sent = <String>[];
  var expiresIn = const Duration(hours: 1);

  /// État renvoyé à la prochaine lecture, à la place du salon éteint à 20 °C.
  List<OnectaClim>? next;

  /// Retient l'envoi d'une commande tant qu'il n'est pas terminé, pour voir l'état entre-temps.
  Completer<void>? gate;
  late DateTime Function() now;

  OnectaTokens _tokens(String pName) =>
      OnectaTokens(access: pName, refresh: 'r-$pName', expiresAt: now().add(expiresIn));

  @override
  Future<OnectaTokens> exchangeCode(OnectaCredentials pCredentials, String pCode) async {
    exchanges++;
    if (failure != null) {
      throw failure!;
    }

    return _tokens('acces-$pCode');
  }

  @override
  Future<OnectaTokens> refresh(OnectaCredentials pCredentials, String pRefreshToken) async {
    refreshes++;
    if (failure != null) {
      throw failure!;
    }

    return _tokens('frais');
  }

  @override
  Future<List<OnectaClim>> devices(String pAccessToken) async {
    reads++;
    if (failure != null) {
      throw failure!;
    }

    return next ??
        const [
          OnectaClim(
            deviceId: 'd',
            embeddedId: 'climateControl',
            name: 'Salon',
            on: false,
            mode: OnectaMode.heating,
            setpoint: 20,
          ),
        ];
  }

  @override
  Future<void> send(String pAccessToken, OnectaClim pClim, OnectaCommand pCommand) async {
    await gate?.future;
    if (failure != null) {
      throw failure!;
    }
    sent.add('${pCommand.characteristic}:${pCommand.body['value']}');
  }
}

void main() {
  late DateTime vNow;
  late _FakeLink vLink;
  late MemoryOnectaStore vStore;
  late OnectaController vController;

  Future<void> connect() async {
    await vController.saveCredentials('id-fictif', 'secret-fictif');
    final vUri = await vController.beginLogin();
    final vState = vUri!.queryParameters['state'];
    await vController.handleLink('$onectaRedirect?code=c1&state=$vState');
  }

  setUp(() {
    vNow = DateTime.utc(2026, 5, 1, 10);
    vLink = _FakeLink()..now = () => vNow;
    vStore = MemoryOnectaStore();
    vController = OnectaController(
      vStore,
      vLink,
      clock: () => vNow,
      random: Random(1),
      detail: MemoryDetailLog(pNow: () => vNow, on: true),
    );
  });

  test('sans identifiants, pas de connexion', () async {
    expect(vController.hasCredentials, isFalse);
    expect(await vController.beginLogin(), isNull);
    await vController.saveCredentials('  ', 'x');
    expect(vController.hasCredentials, isFalse);
  });

  test('connexion complète : état, climatisations et compteur', () async {
    await connect();
    expect(vController.connected, isTrue);
    expect(vController.waitingForLogin, isFalse);
    expect(vController.clims.single.name, 'Salon');
    expect(vController.usedToday, 1);
    expect(vLink.exchanges, 1);
  });

  test('un retour avec un autre state est ignoré', () async {
    await vController.saveCredentials('id', 'secret');
    await vController.beginLogin();
    expect(await vController.handleLink('$onectaRedirect?code=c1&state=faux'), isFalse);
    expect(vController.connected, isFalse);
    expect(vLink.exchanges, 0);
  });

  test('un retour sans connexion lancée est ignoré', () async {
    await vController.saveCredentials('id', 'secret');
    expect(await vController.handleLink('$onectaRedirect?code=c&state=x'), isFalse);
  });

  test('refus de Daikin : message, pas de jetons', () async {
    await vController.saveCredentials('id', 'secret');
    final vUri = await vController.beginLogin();
    final vState = vUri!.queryParameters['state'];
    expect(await vController.handleLink('$onectaRedirect?error=denied&state=$vState'), isTrue);
    expect(vController.connected, isFalse);
    expect(vController.error, contains('refusée'));
    expect(vController.waitingForLogin, isFalse);
  });

  test('échange du code en échec', () async {
    await vController.saveCredentials('id', 'secret');
    final vUri = await vController.beginLogin();
    vLink.failure = const OnectaException('réponse de connexion illisible');
    await vController.handleLink('$onectaRedirect?code=c&state=${vUri!.queryParameters['state']}');
    expect(vController.connected, isFalse);
    expect(vController.error, 'réponse de connexion illisible');
  });

  test('la connexion en cours survit à un redémarrage', () async {
    await vController.saveCredentials('id', 'secret');
    final vUri = await vController.beginLogin();
    final vSecond = OnectaController(vStore, vLink, clock: () => vNow);
    await vSecond.load();
    expect(vSecond.waitingForLogin, isTrue);
    await vSecond.handleLink('$onectaRedirect?code=c&state=${vUri!.queryParameters['state']}');
    expect(vSecond.connected, isTrue);
  });

  group('ventilation et flux d\'air', () {
    const vFan = {
      'cooling': OnectaFanSettings(
        speed: OnectaFanChoice(value: 'auto', values: ['auto', 'fixed'], settable: true),
        level: OnectaFanLevel(value: 2, min: 1, max: 5, step: 1, settable: true),
        horizontal: OnectaFanChoice(value: 'stop', values: ['stop', 'swing'], settable: true),
        vertical: OnectaFanChoice(value: 'swing', values: ['stop', 'swing'], settable: false),
      ),
    };

    setUp(() async {
      vLink.next = const [
        OnectaClim(
          deviceId: 'd',
          embeddedId: 'climateControl',
          name: 'Salon',
          on: true,
          mode: OnectaMode.cooling,
          setpoint: 24,
          fan: vFan,
        ),
      ];
      await connect();
    });

    test('la vitesse part sur le bon réglage et l\'écran suit', () async {
      final vSent = vLink.sent.length;

      expect(await vController.setFanSpeed(vController.clims.single, 'fixed'), isTrue);

      expect(vLink.sent.skip(vSent), ['fanControl:fixed']);
      expect(vController.clims.single.fan['cooling']!.speed!.value, 'fixed');
    });

    test('le niveau est ramené aux bornes de l\'unité', () async {
      expect(await vController.setFanLevel(vController.clims.single, 9), isTrue);

      expect(vLink.sent.last, 'fanControl:5');
      expect(vController.clims.single.fan['cooling']!.level!.value, 5);
    });

    test('le sens du flux d\'air horizontal change', () async {
      expect(
        await vController.setFanDirection(vController.clims.single, 'swing', pHorizontal: true),
        isTrue,
      );

      expect(vController.clims.single.fan['cooling']!.horizontal!.value, 'swing');
    });

    test('un réglage non modifiable ne part pas', () async {
      final vSent = vLink.sent.length;

      expect(
        await vController.setFanDirection(vController.clims.single, 'stop', pHorizontal: false),
        isFalse,
      );

      expect(vLink.sent.length, vSent);
    });

    test('une commande refusée remet l\'état d\'avant', () async {
      vLink.failure = const OnectaException('refusée');

      expect(await vController.setFanSpeed(vController.clims.single, 'fixed'), isFalse);

      expect(vController.clims.single.fan['cooling']!.speed!.value, 'auto');
    });
  });

  group('lecture', () {
    setUp(connect);

    test('pas de relecture avant l\'écart réglé (60 min), sauf forcée', () async {
      final vReads = vLink.reads;
      await vController.refreshClims();
      expect(vLink.reads, vReads);
      vNow = vNow.add(const Duration(minutes: 16));
      await vController.refreshClims();
      expect(vLink.reads, vReads);
      vNow = vNow.add(const Duration(minutes: 50));
      await vController.refreshClims();
      expect(vLink.reads, vReads + 1);
      await vController.refreshClims(pForce: true);
      expect(vLink.reads, vReads + 2);
    });

    test('écart réglé à 15 minutes, valeur inconnue refusée', () async {
      await vController.setPollMinutes(15);
      await vController.setPollMinutes(7);
      expect(vController.pollMinutes, 15);
      final vReads = vLink.reads;
      vNow = vNow.add(const Duration(minutes: 16));
      await vController.refreshClims();
      expect(vLink.reads, vReads + 1);
    });

    test('l\'état lu est gardé : après un redémarrage, rien à rappeler', () async {
      final vSecond = OnectaController(vStore, vLink, clock: () => vNow);
      await vSecond.load();
      expect(vSecond.clims.single.name, 'Salon');
      final vReads = vLink.reads;
      await vSecond.refreshClims();
      expect(vLink.reads, vReads);
    });

    test('jeton périmé : renouvelé avant la lecture', () async {
      vNow = vNow.add(const Duration(hours: 2));
      await vController.refreshClims(pForce: true);
      expect(vLink.refreshes, 1);
      expect(vController.error, isNull);
    });

    test('jeton refusé : déconnecté, identifiants gardés', () async {
      vLink.failure = const OnectaException('connexion expirée', unauthorized: true);
      await vController.refreshClims(pForce: true);
      expect(vController.connected, isFalse);
      expect(vController.hasCredentials, isTrue);
      expect(vController.error, contains('reconnecte'));
    });

    test('limite du jour : lecture reportée', () async {
      await vStore.save(
        vStore.saved.copyWith(
          budget: OnectaBudget(day: OnectaBudget.dayKey(vNow), used: OnectaBudget.pollStop),
        ),
      );
      await vController.load();
      final vReads = vLink.reads;
      await vController.refreshClims(pForce: true);
      expect(vLink.reads, vReads);
      expect(vController.error, contains('limite'));
    });
  });

  group('commandes', () {
    setUp(connect);

    test('marche, mode et consigne changent l\'état affiché', () async {
      final vClim = vController.clims.single;
      expect(await vController.setPower(vClim, pOn: true), isTrue);
      expect(vController.clims.single.on, isTrue);
      expect(await vController.setMode(vClim, OnectaMode.cooling), isTrue);
      expect(vController.clims.single.mode, OnectaMode.cooling);
      expect(await vController.setSetpoint(vClim, 22.3), isTrue);
      expect(vController.clims.single.setpoint, 22.5);
      expect(vLink.sent.first, 'onOffMode:on');
    });

    test('pas de relecture dans les trois minutes qui suivent une commande, même forcée', () async {
      vNow = vNow.add(const Duration(minutes: 10));
      expect(vController.refreshWait, Duration.zero);
      await vController.setPower(vController.clims.single, pOn: true);
      expect(vController.refreshWait, const Duration(minutes: 3));

      final vReads = vLink.reads;
      await vController.refreshClims(pForce: true);
      expect(vLink.reads, vReads);

      vNow = vNow.add(const Duration(minutes: 3));
      expect(vController.refreshWait, Duration.zero);
      await vController.refreshClims(pForce: true);
      expect(vLink.reads, vReads + 1);
    });

    test('après une lecture, il faut attendre deux minutes avant d\'en demander une autre', () {
      expect(vController.refreshWait, const Duration(minutes: 2));
      vNow = vNow.add(const Duration(minutes: 1));
      expect(vController.refreshWait, const Duration(minutes: 1));
    });

    test('lecture seule : refusée', () async {
      final vReadOnly = ReadOnlyController(MemoryReadOnlyStore());
      await vReadOnly.set(pOn: true);
      final vLocked = OnectaController(vStore, vLink, clock: () => vNow, readOnly: vReadOnly);
      await vLocked.load();
      expect(await vLocked.setPower(vController.clims.single, pOn: true), isFalse);
      expect(vLink.sent, isEmpty);
    });

    test('refus de Daikin : état inchangé', () async {
      vLink.failure = const OnectaException('Daikin a répondu avec le code 500');
      expect(await vController.setPower(vController.clims.single, pOn: true), isFalse);
      expect(vController.clims.single.on, isFalse);
      expect(vController.error, contains('500'));
    });

    test('l\'écran change avant la réponse de Daikin', () async {
      vLink.gate = Completer<void>();
      var vNotified = 0;
      vController.addListener(() => vNotified++);

      final vDone = vController.setPower(vController.clims.single, pOn: true);
      await Future<void>.delayed(Duration.zero);

      expect(vController.clims.single.on, isTrue);
      expect(vNotified, greaterThan(0));
      expect(vLink.sent, isEmpty);

      vLink.gate!.complete();
      expect(await vDone, isTrue);
      expect(vController.clims.single.on, isTrue);
    });

    test('si Daikin refuse après coup, l\'état d\'avant revient', () async {
      vLink.gate = Completer<void>();
      vLink.failure = const OnectaException('Daikin a répondu avec le code 500');

      final vDone = vController.setPower(vController.clims.single, pOn: true);
      await Future<void>.delayed(Duration.zero);
      expect(vController.clims.single.on, isTrue);

      vLink.gate!.complete();
      expect(await vDone, isFalse);
      expect(vController.clims.single.on, isFalse);
    });

    test('apply n\'envoie que ce qui change', () async {
      final vClim = vController.clims.single;
      expect(
        await vController.apply(vClim, pOn: true, pMode: OnectaMode.heating, pSetpoint: 20),
        1,
      );
      expect(vLink.sent, ['onOffMode:on']);
      expect(await vController.apply(vController.clims.single, pOn: true, pSetpoint: 21.2), 1);
      expect(vLink.sent.length, 2);
      expect(vController.clims.single.setpoint, 21);
      expect(await vController.apply(vController.clims.single, pOn: true, pSetpoint: 21), 0);
      expect(vLink.sent.length, 2);
    });

    test('apply s\'arrête à la première commande refusée', () async {
      vLink.failure = const OnectaException('Daikin a répondu avec le code 500');
      expect(await vController.apply(vController.clims.single, pOn: true, pSetpoint: 22), isNull);
      expect(vLink.sent, isEmpty);
    });

    test('consigne impossible en mode sec', () async {
      final vDry = vController.clims.single.copyWith(mode: OnectaMode.dry);
      expect(await vController.setSetpoint(vDry, 20), isFalse);
      expect(await vController.setSetpoint(vDry.copyWith(), 20), isFalse);
    });

    test('limite du jour : commande refusée avant d\'être envoyée', () async {
      await vStore.save(
        vStore.saved.copyWith(
          budget: OnectaBudget(day: OnectaBudget.dayKey(vNow), used: OnectaBudget.commandStop),
        ),
      );
      await vController.load();
      expect(await vController.setPower(vController.clims.single, pOn: true), isFalse);
      expect(vLink.sent, isEmpty);
    });
  });

  test('chaque commande acceptée entre dans l\'historique des commandes', () async {
    final vLog = CommandLog(MemoryCommandStore());
    vController = OnectaController(
      vStore,
      vLink,
      clock: () => vNow,
      random: Random(1),
      commands: vLog,
    );
    await connect();
    final vClim = vController.clims.single;
    await vController.setPower(vClim, pOn: true);
    await vController.setMode(vController.clims.single, OnectaMode.cooling);
    await vController.setSetpoint(vController.clims.single, 22.3, pSource: CommandSource.plan);

    // La plus récente d'abord
    expect(vLog.history.map((pEntry) => pEntry.text), [
      'clim ${vClim.name} : consigne 22,5 °C',
      'clim ${vClim.name} : mode froid',
      'clim ${vClim.name} : marche',
    ]);
    expect(vLog.history.every((pEntry) => pEntry.kind == CommandKind.ac), isTrue);
    expect(vLog.history.first.source, CommandSource.plan);
    expect(vLog.history.last.source, CommandSource.manual);
  });

  test('une commande refusée avant l\'envoi n\'entre pas dans l\'historique', () async {
    final vLog = CommandLog(MemoryCommandStore());
    vController = OnectaController(
      vStore,
      vLink,
      clock: () => vNow,
      random: Random(1),
      commands: vLog,
    );
    await connect();
    await vStore.save(
      vStore.saved.copyWith(
        budget: OnectaBudget(day: OnectaBudget.dayKey(vNow), used: OnectaBudget.commandStop),
      ),
    );
    await vController.load();
    await vController.setPower(vController.clims.single, pOn: true);

    expect(vLog.history, isEmpty);
  });

  test('chaque lecture réussie est signalée avec les unités lues', () async {
    final vSeen = <String>[];
    vController = OnectaController(
      vStore,
      vLink,
      clock: () => vNow,
      random: Random(1),
      onRead: (pClims, pAt) async => vSeen.add('${pClims.length}@${pAt.hour}'),
    );
    await connect();
    expect(vSeen, ['1@10']);
  });

  test('le journal détaillé note le compteur de requêtes à chaque appel', () async {
    final vDetail = MemoryDetailLog(pNow: () => vNow, on: true);
    vController = OnectaController(
      vStore,
      vLink,
      clock: () => vNow,
      random: Random(1),
      detail: vDetail,
    );
    await connect();
    expect(vDetail.text, contains('requêtes du jour : 1 sur 200'));

    await vController.setPower(vController.clims.single, pOn: true);
    expect(vDetail.text, contains('onOffMode envoyé, requêtes du jour : 2 sur 200'));
  });

  test('la consigne du bouton se règle par demi-degrés, bornée, et se relit', () async {
    expect(vController.quickSetpoint, 21);

    await vController.setQuickSetpoint(22.3);
    expect(vController.quickSetpoint, 22.5);
    await vController.setQuickSetpoint(40);
    expect(vController.quickSetpoint, quickSetpointMax);
    await vController.setQuickSetpoint(5);
    expect(vController.quickSetpoint, quickSetpointMin);

    await vController.setQuickSetpoint(22);
    final vAgain = OnectaController(vStore, vLink, clock: () => vNow);
    await vAgain.load();
    expect(vAgain.quickSetpoint, 22);
  });

  test('l\'état est signalé après une lecture et après chaque commande acceptée', () async {
    final vSeen = <bool>[];
    vController = OnectaController(
      vStore,
      vLink,
      clock: () => vNow,
      random: Random(1),
      onState: (pClims, pAt) async => vSeen.add(pClims.single.on),
    );
    await connect();
    expect(vSeen, [false]);

    await vController.setPower(vController.clims.single, pOn: true);
    expect(vSeen, [false, true]);

    vLink.failure = const OnectaException('Daikin a répondu avec le code 500');
    await vController.setPower(vController.clims.single, pOn: false);
    expect(vSeen, [false, true]);
  });

  test('déconnexion garde les identifiants, « oublier » les retire', () async {
    await connect();
    await vController.logout();
    expect(vController.connected, isFalse);
    expect(vController.hasCredentials, isTrue);
    await vController.forget();
    expect(vController.hasCredentials, isFalse);
    expect(vStore.saved.credentials, isNull);
  });

  group('changements hors de l\'appli', () {
    const salonChaud = OnectaClim(
      deviceId: 'd',
      embeddedId: 'climateControl',
      name: 'Salon',
      on: true,
      mode: OnectaMode.heating,
      setpoint: 28,
    );

    late CommandLog vLog;

    setUp(() async {
      vLog = CommandLog(MemoryCommandStore());
      vController = OnectaController(
        vStore,
        vLink,
        clock: () => vNow,
        random: Random(1),
        commands: vLog,
      );
      await connect();
    });

    test(
      'un réglage différent à la lecture suivante est noté, sans commande de l\'appli',
      () async {
        vLink.next = const [salonChaud];
        vNow = vNow.add(const Duration(minutes: 10));
        await vController.refreshClims(pForce: true);

        expect(vLog.history, hasLength(1));
        expect(vLog.history.single.text, 'clim Salon : marche, consigne 28,0 °C');
        expect(vLog.history.single.source, CommandSource.external);
      },
    );

    test('un réglage qui n\'a pas changé ne note rien', () async {
      vNow = vNow.add(const Duration(minutes: 10));
      await vController.refreshClims(pForce: true);

      expect(vLog.history, isEmpty);
    });

    test('une commande de l\'appli explique le changement', () async {
      await vController.setPower(vController.clims.single, pOn: true);
      vLink.next = const [salonChaud];
      vNow = vNow.add(const Duration(minutes: 5));
      await vController.refreshClims(pForce: true);

      expect(vLog.history.where((pEntry) => pEntry.source == CommandSource.external), isEmpty);
    });

    test('après une longue absence, l\'écart n\'est pas attribué à l\'extérieur', () async {
      vLink.next = const [salonChaud];
      vNow = vNow.add(const Duration(hours: 3));
      await vController.refreshClims(pForce: true);

      expect(vLog.history, isEmpty);
    });

    test('une clim hors ligne ne compte pas', () async {
      vLink.next = [
        const OnectaClim(
          deviceId: 'd',
          embeddedId: 'climateControl',
          name: 'Salon',
          on: true,
          online: false,
        ),
      ];
      vNow = vNow.add(const Duration(minutes: 10));
      await vController.refreshClims(pForce: true);

      expect(vLog.history, isEmpty);
    });
  });
}
