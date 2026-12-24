import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:home/background/runners/exchange_runner.dart';
import 'package:home/logic/alert_history.dart';
import 'package:home/logic/alerts.dart';
import 'package:home/logic/climate_exchange.dart';
import 'package:home/logic/exchange_folder.dart';
import 'package:home/logic/home_mode.dart';
import 'package:home/logic/pending_readings.dart';
import 'package:home/logic/reading.dart';
import 'package:home/storage/background_files.dart';
import 'package:home/storage/detail_log.dart';
import 'package:home/storage/file_sensor_store.dart';

void main() {
  late Directory vFolder;
  late Directory vTarget;
  late BackgroundFiles vFiles;
  final vNow = DateTime(2026, 11, 29, 12);

  setUp(() async {
    vFolder = Directory.systemTemp.createTempSync('home_exchange_runner');
    vTarget = Directory.systemTemp.createTempSync('home_exchange_target');
    vFiles = BackgroundFiles(vFolder);
    await FileSensorStore(File('${vFolder.path}/capteurs.json')).save([
      Sensor(
        name: 'Salon',
        readings: [Reading(at: DateTime(2026, 11, 29, 11, 50), temp: 20, humidity: 50)],
      ),
    ]);
  });
  tearDown(() {
    vFolder.deleteSync(recursive: true);
    vTarget.deleteSync(recursive: true);
  });

  List<String> names() => vTarget.listSync().map((pF) => pF.uri.pathSegments.last).toList()..sort();

  Future<void> relay() async {
    await vFiles.setHomeMode(HomeMode.relay);
    await vFiles.setExchangeFolder(vTarget.path);
  }

  test('un téléphone normal ne dépose rien', () async {
    await vFiles.setExchangeFolder(vTarget.path);

    expect(await publishIfDue(pFolder: vFolder, pNow: vNow), isFalse);
    expect(names(), isEmpty);
  });

  test('un relais sans dossier choisi ne dépose rien', () async {
    await vFiles.setHomeMode(HomeMode.relay);

    expect(await publishIfDue(pFolder: vFolder, pNow: vNow), isFalse);
  });

  test('le relais dépose ses relevés, pending compris, et ses alertes', () async {
    await relay();
    await vFiles.appendPending(
      pendingLine('Salon', Reading(at: DateTime(2026, 11, 29, 11, 55), temp: 21, humidity: 52)),
    );
    await vFiles.saveAlertHistory([
      AlertEntry(at: DateTime(2026, 11, 29, 9), sensorName: 'Salon', kind: AlertKind.humidity),
    ]);
    final vLog = MemoryDetailLog(on: true);

    expect(await publishIfDue(pFolder: vFolder, pNow: vNow, pDetail: vLog), isTrue);

    final vTag = await vFiles.deviceTag();
    expect(names(), [alertsFileFor(vTag), exchangeFileFor(vTag)]);
    final vSensors = parseExchange(
      File('${vTarget.path}/${exchangeFileFor(vTag)}').readAsStringSync(),
    );
    expect(vSensors.single.readings.length, 2);
    expect(vSensors.single.last!.temp, 21);
    final vAlerts = parseAlertHistory(
      File('${vTarget.path}/${alertsFileFor(vTag)}').readAsStringSync(),
    );
    expect(vAlerts.single.kind, AlertKind.humidity);
    expect((await vFiles.exchangeState()).lastPublish, vNow);
    expect(vLog.text, contains('[echange] dépôt fait : 1 capteur(s)'));
  });

  test('pas de nouveau dépôt avant dix minutes', () async {
    await relay();
    await publishIfDue(pFolder: vFolder, pNow: vNow);

    expect(
      await publishIfDue(pFolder: vFolder, pNow: vNow.add(const Duration(minutes: 9))),
      isFalse,
    );
    expect(
      await publishIfDue(pFolder: vFolder, pNow: vNow.add(const Duration(minutes: 10))),
      isTrue,
    );
  });

  test('un dossier disparu est noté dans l\'état et le journal, sans lever', () async {
    await relay();
    final vGone = Directory('${vTarget.path}/disparu');
    await vFiles.setExchangeFolder(vGone.path);
    final vLog = MemoryDetailLog(on: true);

    expect(await publishIfDue(pFolder: vFolder, pNow: vNow, pDetail: vLog), isFalse);

    final vState = await vFiles.exchangeState();
    expect(vState.lastPublish, isNull);
    expect(vState.lastError, startsWith('dossier inutilisable'));
    expect(vLog.text, contains('[echange] dépôt impossible'));
    expect(vGone.existsSync(), isFalse);
  });

  test('un dépôt réussi efface le problème précédent', () async {
    await relay();
    await vFiles.saveExchangeState(const ExchangeState(lastError: 'ancien problème'));

    await publishIfDue(pFolder: vFolder, pNow: vNow);

    expect((await vFiles.exchangeState()).lastError, isNull);
  });

  test('le fichier déposé est du JSON d\'échange valide', () async {
    await relay();
    await publishIfDue(pFolder: vFolder, pNow: vNow);

    final vTag = await vFiles.deviceTag();
    final vText = File('${vTarget.path}/${exchangeFileFor(vTag)}').readAsStringSync();
    expect(jsonDecode(vText), isA<Map<String, dynamic>>());
  });
}
