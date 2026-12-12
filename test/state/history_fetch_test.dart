import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:home/state/history_fetch.dart';
import 'package:home/state/sensors_controller.dart';
import 'package:home/storage/background_files.dart';
import 'package:home/storage/sensor_store.dart';

import '../support/fake_link.dart';

void main() {
  const vDevice = (id: 'x', name: 'TP357S (1234)');
  final vAt = DateTime(2026, 12, 12, 13, 47, 20);

  late Directory vFolder;
  late BackgroundFiles vFiles;
  late FakeTp357Link vLink;
  late SensorsController vSensors;

  setUp(() {
    vFolder = Directory.systemTemp.createTempSync('home_history_fetch');
    vFiles = BackgroundFiles(vFolder);
    vLink = FakeTp357Link();
    vSensors = SensorsController(MemorySensorStore());
  });
  tearDown(() => vFolder.deleteSync(recursive: true));

  test('le Bluetooth est signalé occupé pendant la récupération, puis libéré', () async {
    final vResult = fetchHistory(
      pLink: vLink,
      pDevice: vDevice,
      pController: vSensors,
      pAt: vAt,
      pFiles: vFiles,
    );
    await Future<void>.delayed(const Duration(milliseconds: 50));
    vLink.historyLines.add('fenêtre 28800 minutes');
    await Future<void>.delayed(const Duration(milliseconds: 100));

    expect(await vFiles.bluetoothBusy(DateTime.now()), isTrue);

    vLink.historyLines.add('relevé terminé');
    final vDone = await vResult;

    expect(vDone.completed, isTrue);
    expect(vDone.imported, 0);
    expect(await vFiles.bluetoothBusy(DateTime.now()), isFalse);
  });

  test('une récupération interrompue n\'importe rien et libère le Bluetooth', () async {
    final vResult = fetchHistory(
      pLink: vLink,
      pDevice: vDevice,
      pController: vSensors,
      pAt: vAt,
      pFiles: vFiles,
    );
    await Future<void>.delayed(const Duration(milliseconds: 50));
    vLink.historyLines.add('relevé interrompu : timeout');
    final vDone = await vResult;

    expect(vDone.completed, isFalse);
    expect(vSensors.sensors, isEmpty);
    expect(await vFiles.bluetoothBusy(DateTime.now()), isFalse);
  });

  test('une récupération annulée s\'arrête à la ligne suivante', () async {
    var vCancelled = false;
    final vResult = fetchHistory(
      pLink: vLink,
      pDevice: vDevice,
      pController: vSensors,
      pAt: vAt,
      pCancelled: () => vCancelled,
    );
    await Future<void>.delayed(const Duration(milliseconds: 50));
    vCancelled = true;
    vLink.historyLines.add('fenêtre 28800 minutes');

    expect((await vResult).completed, isFalse);
  });
}
