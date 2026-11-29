import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:home/background/service_watch.dart';
import 'package:home/logic/pending_readings.dart';
import 'package:home/storage/background_files.dart';
import 'package:home/storage/detail_log.dart';

import '../support/fake_background.dart';

void main() {
  late Directory vFolder;
  late BackgroundFiles vFiles;
  late FakeBackgroundControl vControl;
  late MemoryDetailLog vDetail;

  setUp(() {
    vFolder = Directory.systemTemp.createTempSync('service_watch');
    vFiles = BackgroundFiles(vFolder);
    vControl = FakeBackgroundControl();
    vDetail = MemoryDetailLog(on: true);
  });

  tearDown(() => vFolder.deleteSync(recursive: true));

  Future<ServiceStatus> check() => ensureReadingService(
    pFiles: vFiles,
    pControl: vControl,
    pDetail: vDetail,
    pTitle: 'titre',
    pText: 'texte',
  );

  test('sans capteur suivi, rien ne démarre et le journal le dit', () async {
    final vStatus = await check();

    expect(vStatus.followed, 0);
    expect(vStatus.started, isFalse);
    expect(vControl.starts, 0);
    expect(vDetail.text, contains('aucun capteur suivi'));
  });

  test('des capteurs suivis et un service arrêté : il est relancé', () async {
    await vFiles.saveFollowed([const FollowedDevice(id: 'a', name: 'TP357 (1A2B)')]);

    final vStatus = await check();

    expect(vControl.starts, 1);
    expect(vStatus.started, isTrue);
    expect(vStatus.running, isTrue);
    expect(vDetail.text, contains('1 capteur(s) suivi(s), service arrêté'));
    expect(vDetail.text, contains('service relancé'));
  });

  test('un service déjà en marche n\'est pas relancé', () async {
    await vFiles.saveFollowed([const FollowedDevice(id: 'a', name: 'TP357 (1A2B)')]);
    vControl.running = true;

    final vStatus = await check();

    expect(vControl.starts, 0);
    expect(vStatus.running, isTrue);
    expect(vDetail.text, contains('service en marche'));
  });

  test('une relance refusée est notée et le service reste arrêté', () async {
    await vFiles.saveFollowed([const FollowedDevice(id: 'a', name: 'TP357 (1A2B)')]);
    vControl.allowed = false;

    final vStatus = await check();

    expect(vStatus.running, isFalse);
    expect(vDetail.text, contains('relance refusée'));
  });

  test('l\'économie de batterie active est signalée', () async {
    final vStatus = await check();

    expect(vStatus.exempt, isFalse);
    expect(vDetail.text, contains('économie de batterie active'));
  });
}
