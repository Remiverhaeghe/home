import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/reading.dart';
import 'package:home/state/sensors_controller.dart';
import 'package:home/storage/detail_log.dart';
import 'package:home/storage/sensor_store.dart';

import '../support/fake_link.dart';

void main() {
  test('la recherche s\'arrête dès que tous les capteurs attendus sont vus', () async {
    final vController = SensorsController(MemorySensorStore());
    final vLink = FakeTp357Link();
    final vDetail = MemoryDetailLog(on: true);

    // Délai de recherche long : sans arrêt anticipé, le test dépasserait son délai
    final vDone = vController.refreshFromBluetooth(
      vLink,
      pScan: const Duration(seconds: 30),
      pWait: const Duration(milliseconds: 100),
      pExpected: 2,
      pDetail: vDetail,
    );
    vLink.devices.add((id: '1', name: 'TP357 (A1B2)'));
    vLink.devices.add((id: '2', name: 'TP357 (C3D4)'));
    await Future<void>.delayed(const Duration(milliseconds: 50));
    vLink.liveValues.add((temp: 20, humidity: 50));

    expect(await vDone.timeout(const Duration(seconds: 5)), greaterThanOrEqualTo(1));
    expect(vDetail.text, contains('recherche : 2 capteur(s) vu(s)'));
    expect(vDetail.text, contains('(attendus : 2)'));
  });

  test('un échec de lecture est noté avec son rang et sa cause', () async {
    final vController = SensorsController(MemorySensorStore());
    final vLink = FakeTp357Link();
    final vDetail = MemoryDetailLog(on: true);

    final vDone = vController.refreshFromBluetooth(
      vLink,
      pScan: const Duration(milliseconds: 20),
      pWait: const Duration(milliseconds: 60),
      pDetail: vDetail,
    );
    vLink.devices.add((id: '1', name: 'TP357 (A1B2)'));
    await vDone;

    expect(vDetail.text, contains('capteur 1 TP357 (A1B2) : échec après'));
    expect(vDetail.text, contains('TimeoutException'));
    expect(vDetail.text, contains('1 capteur(s) à portée, 0 mesure(s) lue(s)'));
  });

  test('rafraîchir lit une mesure sur chaque capteur à portée', () async {
    final vStore = MemorySensorStore();
    final vController = SensorsController(vStore);
    final vLink = FakeTp357Link();

    final vDone = vController.refreshFromBluetooth(
      vLink,
      pScan: const Duration(milliseconds: 50),
      pWait: const Duration(seconds: 2),
    );
    vLink.devices.add((id: '1', name: 'TP357 (A1B2)'));
    await Future<void>.delayed(const Duration(milliseconds: 150));
    vLink.liveValues.add((temp: 19.5, humidity: 48));

    expect(await vDone, 1);
    expect(vStore.saved.single.name, 'TP357 (A1B2)');
    expect(vStore.saved.single.last!.temp, 19.5);
  });

  test('un capteur qui ne répond pas est passé', () async {
    final vController = SensorsController(MemorySensorStore());
    final vLink = FakeTp357Link();

    final vDone = vController.refreshFromBluetooth(
      vLink,
      pScan: const Duration(milliseconds: 20),
      pWait: const Duration(milliseconds: 60),
    );
    vLink.devices.add((id: '1', name: 'TP357 (A1B2)'));

    expect(await vDone, 0);
    expect(vController.sensors, isEmpty);
  });

  test('importReadings crée le capteur puis complète le même sans doublon', () async {
    final vStore = MemorySensorStore();
    final vController = SensorsController(vStore);
    final vFirst = Reading(at: DateTime(2025, 1, 19, 10, 30), temp: 15, humidity: 40);
    final vSecond = Reading(at: DateTime(2025, 1, 19, 10, 40), temp: 16, humidity: 41);

    expect(await vController.importReadings('Bureau', [vFirst]), 1);
    expect(await vController.importReadings('bureau', [vFirst, vSecond]), 2);

    expect(vStore.saved, hasLength(1));
    expect(vStore.saved.single.readings, hasLength(2));
  });

  test('refreshIfStale lance la première actualisation, puis attend le délai', () async {
    final vController = SensorsController(MemorySensorStore());
    final vLink = FakeTp357Link();
    final vStart = DateTime(2026, 11, 28, 12);

    expect(vController.lastRefresh, isNull);
    final vFirst = vController.refreshIfStale(
      vLink,
      vStart,
      pScan: const Duration(milliseconds: 20),
    );
    expect(vController.lastRefresh, vStart);
    // Personne à portée : la recherche se termine sans capteur
    expect(await vFirst, 0);

    expect(
      await vController.refreshIfStale(
        vLink,
        vStart.add(const Duration(minutes: 9)),
        pScan: const Duration(milliseconds: 20),
      ),
      isNull,
    );
    expect(vController.lastRefresh, vStart);

    final vAgain = vController.refreshIfStale(
      vLink,
      vStart.add(const Duration(minutes: 10)),
      pScan: const Duration(milliseconds: 20),
    );
    expect(vController.lastRefresh, vStart.add(const Duration(minutes: 10)));
    expect(await vAgain, 0);
  });

  test(
    'à l\'ouverture, des mesures récentes évitent une connexion qui ferait échouer le relevé',
    () async {
      final vController = SensorsController(MemorySensorStore());
      final vLink = FakeTp357Link();
      final vDetail = MemoryDetailLog(on: true);
      final vNow = DateTime(2026, 12, 5, 15, 40);
      await vController.addLiveReading(
        'TP357 (A1B2)',
        Reading(at: vNow.subtract(const Duration(minutes: 3)), temp: 20, humidity: 50),
      );
      await vController.addLiveReading(
        'TP357 (C3D4)',
        Reading(at: vNow.subtract(const Duration(minutes: 8)), temp: 21, humidity: 48),
      );

      expect(await vController.refreshIfStale(vLink, vNow, pDetail: vDetail), isNull);
      expect(vController.lastRefresh, isNull);
      expect(vDetail.text, contains('mesures récentes, pas de connexion'));

      // Un capteur sans mesure récente : la lecture a lieu
      await vController.addLiveReading(
        'TP357 (E5F6)',
        Reading(at: vNow.subtract(const Duration(hours: 2)), temp: 19, humidity: 55),
      );
      final vRead = vController.refreshIfStale(
        vLink,
        vNow,
        pScan: const Duration(milliseconds: 20),
        pDetail: vDetail,
      );

      expect(await vRead, 0);
      expect(vController.lastRefresh, vNow);
    },
  );

  test('les capteurs sont lus l\'un après l\'autre, pas en même temps', () async {
    final vController = SensorsController(MemorySensorStore());
    final vLink = FakeTp357Link();
    final vDetail = MemoryDetailLog(on: true);
    final vWatch = Stopwatch()..start();

    final vDone = vController.refreshFromBluetooth(
      vLink,
      pScan: const Duration(milliseconds: 20),
      pWait: const Duration(milliseconds: 200),
      pDetail: vDetail,
    );
    vLink.devices.add((id: '1', name: 'TP357 (A1B2)'));
    vLink.devices.add((id: '2', name: 'TP357 (C3D4)'));
    await Future<void>.delayed(const Duration(milliseconds: 100));

    expect(await vDone, 0);
    expect(vWatch.elapsedMilliseconds, greaterThanOrEqualTo(380));
    final vText = vDetail.text;
    expect(
      vText.indexOf('capteur 1 TP357 (A1B2) : échec'),
      lessThan(vText.indexOf('capteur 2 TP357 (C3D4) : échec')),
    );
    expect(vText, contains('tour en'));
  });

  test(
    'à l\'ouverture, un tour en arrière-plan en cours fait attendre, puis ses mesures suffisent',
    () async {
      final vController = SensorsController(MemorySensorStore());
      final vLink = FakeTp357Link();
      final vDetail = MemoryDetailLog(on: true);
      final vNow = DateTime.now();
      var vChecks = 0;
      var vHeld = 0;

      final vResult = await vController.refreshIfStale(
        vLink,
        vNow,
        pDetail: vDetail,
        pPoll: const Duration(milliseconds: 1),
        pRoundRunning: () async {
          vChecks++;
          if (vChecks == 3) {
            // Le tour se termine en rangeant une mesure récente
            await vController.addLiveReading(
              'TP357 (A1B2)',
              Reading(at: vNow, temp: 20, humidity: 50),
            );
          }

          return vChecks < 3;
        },
        pHold: () async => vHeld++,
      );

      expect(vResult, isNull);
      expect(vHeld, 0);
      expect(vDetail.text, contains('relevé en arrière-plan en cours : attente de sa fin'));
      expect(vDetail.text, contains('mesures récentes, pas de connexion'));
    },
  );

  test('l\'actualisation tient le Bluetooth le temps de se connecter, et le rend', () async {
    final vController = SensorsController(MemorySensorStore());
    final vEvents = <String>[];

    final vResult = await vController.refreshIfStale(
      FakeTp357Link(),
      DateTime(2026, 12, 15, 23),
      pScan: const Duration(milliseconds: 20),
      pRoundRunning: () async => false,
      pHold: () async => vEvents.add('tient'),
      pRelease: () async => vEvents.add('rend'),
    );

    expect(vResult, 0);
    expect(vEvents, ['tient', 'rend']);
  });

  test('l\'attente d\'un tour s\'arrête au bout du délai', () async {
    final vController = SensorsController(MemorySensorStore());
    var vChecks = 0;

    final vResult = await vController.refreshIfStale(
      FakeTp357Link(),
      DateTime(2026, 12, 15, 23),
      pScan: const Duration(milliseconds: 20),
      pPoll: const Duration(milliseconds: 1),
      pWaitMax: const Duration(milliseconds: 5),
      pRoundRunning: () async {
        vChecks++;

        return true;
      },
    );

    expect(vResult, 0);
    expect(vChecks, lessThanOrEqualTo(7));
    expect(vController.lastRefresh, DateTime(2026, 12, 15, 23, 0, 0, 5));
  });
}
