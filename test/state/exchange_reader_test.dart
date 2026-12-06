import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/alert_history.dart';
import 'package:home/logic/alerts.dart';
import 'package:home/logic/climate_exchange.dart';
import 'package:home/logic/exchange_folder.dart';
import 'package:home/logic/reading.dart';
import 'package:home/state/exchange_reader.dart';
import 'package:home/state/sensors_controller.dart';
import 'package:home/storage/background_files.dart';
import 'package:home/storage/detail_log.dart';
import 'package:home/storage/sensor_store.dart';

import '../support/fake_background.dart';

void main() {
  late Directory vFolder;
  late Directory vTarget;
  late BackgroundFiles vFiles;
  late MemorySensorStore vStore;
  late SensorsController vSensors;
  final vNow = DateTime(2026, 11, 29, 12);

  setUp(() async {
    vFolder = Directory.systemTemp.createTempSync('home_reader');
    vTarget = Directory.systemTemp.createTempSync('home_reader_target');
    vFiles = BackgroundFiles(vFolder);
    vStore = MemorySensorStore();
    vSensors = SensorsController(vStore);
    await vSensors.load();
  });
  tearDown(() {
    vFolder.deleteSync(recursive: true);
    vTarget.deleteSync(recursive: true);
  });

  void relayFiles({List<AlertEntry> pAlerts = const [], DateTime? pLast}) {
    final vLast = pLast ?? DateTime(2026, 11, 29, 11, 58);
    File('${vTarget.path}/home-releves-bbbbbb.json').writeAsStringSync(
      exchangeJson([
        Sensor(
          name: 'Salon',
          readings: [Reading(at: vLast, temp: 19.5, humidity: 48)],
        ),
      ]),
    );
    File('${vTarget.path}/home-alertes-bbbbbb.jsonl').writeAsStringSync(alertHistoryText(pAlerts));
  }

  AlertEntry alert(int pHour) =>
      AlertEntry(at: DateTime(2026, 11, 29, pHour), sensorName: 'Salon', kind: AlertKind.frost);

  test('sans dossier choisi, rien n\'est lu', () async {
    final vResult = await readExchangeFolder(pFiles: vFiles, pSensors: vSensors, pNow: vNow);

    expect(vResult.devices, 0);
    expect(vResult.problem, isNull);
    expect(vStore.saved, isEmpty);
  });

  test('les relevés du relais sont rangés et la date du dernier se retient', () async {
    relayFiles();
    await vFiles.setExchangeFolder(vTarget.path);

    final vResult = await readExchangeFolder(pFiles: vFiles, pSensors: vSensors, pNow: vNow);

    expect(vResult.devices, 1);
    expect(vResult.sensors, 1);
    expect(vSensors.sensors.single.last!.temp, 19.5);
    final vState = await vFiles.exchangeState();
    expect(vState.lastRead, vNow);
    expect(vState.lastRelayReading, DateTime(2026, 11, 29, 11, 58));
  });

  test('relire le même fichier ne double pas les relevés', () async {
    relayFiles();
    await vFiles.setExchangeFolder(vTarget.path);

    await readExchangeFolder(pFiles: vFiles, pSensors: vSensors, pNow: vNow);
    await readExchangeFolder(pFiles: vFiles, pSensors: vSensors, pNow: vNow);

    expect(vSensors.sensors.single.readings.length, 1);
  });

  test('à la première lecture, les alertes anciennes ne sonnent pas', () async {
    relayFiles(pAlerts: [alert(8)]);
    await vFiles.setExchangeFolder(vTarget.path);
    final vNotifier = FakeAlertNotifier();

    final vResult = await readExchangeFolder(
      pFiles: vFiles,
      pSensors: vSensors,
      pNow: vNow,
      pNotifier: vNotifier,
    );

    expect(vResult.alerts, 0);
    expect(vNotifier.shown, isEmpty);
    expect(await vFiles.exchangeAlertsSeen(), DateTime(2026, 11, 29, 8));
  });

  test('une alerte déposée après la première lecture est notifiée une seule fois', () async {
    relayFiles(pAlerts: [alert(8)]);
    await vFiles.setExchangeFolder(vTarget.path);
    final vNotifier = FakeAlertNotifier();
    await readExchangeFolder(pFiles: vFiles, pSensors: vSensors, pNow: vNow, pNotifier: vNotifier);

    relayFiles(pAlerts: [alert(8), alert(11)]);
    final vSecond = await readExchangeFolder(
      pFiles: vFiles,
      pSensors: vSensors,
      pNow: vNow,
      pNotifier: vNotifier,
    );
    final vThird = await readExchangeFolder(
      pFiles: vFiles,
      pSensors: vSensors,
      pNow: vNow,
      pNotifier: vNotifier,
    );

    expect(vSecond.alerts, 1);
    expect(vThird.alerts, 0);
    expect(vNotifier.shown.length, 1);
    expect(vNotifier.shown.single.single.sensorName, 'Salon');
    expect(vNotifier.shown.single.single.kind, AlertKind.frost);
  });

  test('sans alerte ni date vue, la lecture fixe la date à maintenant', () async {
    relayFiles();
    await vFiles.setExchangeFolder(vTarget.path);

    await readExchangeFolder(pFiles: vFiles, pSensors: vSensors, pNow: vNow);

    expect(await vFiles.exchangeAlertsSeen(), vNow);
  });

  test('le propre fichier de l\'appareil n\'est pas relu', () async {
    final vTag = await vFiles.deviceTag();
    File('${vTarget.path}/${exchangeFileFor(vTag)}').writeAsStringSync(
      exchangeJson([
        Sensor(
          name: 'Cave',
          readings: [Reading(at: DateTime(2026, 11, 29, 11), temp: 12, humidity: 70)],
        ),
      ]),
    );
    await vFiles.setExchangeFolder(vTarget.path);

    final vResult = await readExchangeFolder(pFiles: vFiles, pSensors: vSensors, pNow: vNow);

    expect(vResult.devices, 0);
    expect(vSensors.sensors, isEmpty);
  });

  test('un fichier abîmé est refusé et noté, les autres sont lus', () async {
    relayFiles();
    File('${vTarget.path}/home-releves-cccccc.json').writeAsStringSync('pas du json');
    await vFiles.setExchangeFolder(vTarget.path);
    final vLog = MemoryDetailLog(on: true);

    final vResult = await readExchangeFolder(
      pFiles: vFiles,
      pSensors: vSensors,
      pNow: vNow,
      pDetail: vLog,
    );

    expect(vResult.devices, 2);
    expect(vResult.sensors, 1);
    expect(vLog.text, contains('fichier de cccccc refusé'));
  });

  test('un dossier disparu est noté dans l\'état et le journal', () async {
    await vFiles.setExchangeFolder('${vTarget.path}/disparu');
    final vLog = MemoryDetailLog(on: true);

    final vResult = await readExchangeFolder(
      pFiles: vFiles,
      pSensors: vSensors,
      pNow: vNow,
      pDetail: vLog,
    );

    expect(vResult.problem, startsWith('dossier inutilisable'));
    expect((await vFiles.exchangeState()).lastError, vResult.problem);
    expect(vLog.text, contains('[echange] lecture impossible'));
  });

  test(
    'un relais muet depuis quatre heures : une alerte, une seule par tranche de six heures',
    () async {
      relayFiles(pLast: DateTime(2026, 11, 29, 8));
      await vFiles.setExchangeFolder(vTarget.path);
      final vNotifier = FakeAlertNotifier();

      await readExchangeFolder(
        pFiles: vFiles,
        pSensors: vSensors,
        pNow: vNow,
        pNotifier: vNotifier,
      );
      await readExchangeFolder(
        pFiles: vFiles,
        pSensors: vSensors,
        pNow: vNow.add(const Duration(minutes: 10)),
        pNotifier: vNotifier,
      );

      expect(vNotifier.shown, hasLength(1));
      expect(vNotifier.shown.single.single.kind, AlertKind.relayPhoneSilent);
      expect(vNotifier.shown.single.single.value, 4);
      expect((await vFiles.loadAlertHistory()).single.kind, AlertKind.relayPhoneSilent);
    },
  );

  test('un relais récent ne déclenche rien', () async {
    relayFiles();
    await vFiles.setExchangeFolder(vTarget.path);
    final vNotifier = FakeAlertNotifier();

    await readExchangeFolder(pFiles: vFiles, pSensors: vSensors, pNow: vNow, pNotifier: vNotifier);

    expect(vNotifier.shown, isEmpty);
    expect(await vFiles.loadAlertHistory(), isEmpty);
  });
}
