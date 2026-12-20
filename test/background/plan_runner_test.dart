import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:home/background/runners/plan_runner.dart';
import 'package:home/logic/ac_units.dart';
import 'package:home/logic/comfort.dart';
import 'package:home/logic/native_action.dart';
import 'package:home/logic/onecta.dart';
import 'package:home/logic/onecta_account.dart';
import 'package:home/net/onecta_link.dart';
import 'package:home/logic/pending_readings.dart';
import 'package:home/logic/plan.dart';
import 'package:home/logic/pellet.dart';
import 'package:home/logic/reading.dart';
import 'package:home/logic/vacation.dart';
import 'package:home/storage/ac_store.dart';
import 'package:home/storage/background_files.dart';
import 'package:home/storage/file_sensor_store.dart';
import 'package:home/storage/native_inbox.dart';
import 'package:home/storage/onecta_store.dart';
import 'package:home/storage/pellet_store.dart';
import 'package:home/storage/plan_store.dart';

import '../support/fake_daikin.dart';
import '../support/fake_pellet.dart';

class _CountingOnecta implements OnectaLink {
  var reads = 0;

  @override
  Future<OnectaTokens> exchangeCode(OnectaCredentials pCredentials, String pCode) =>
      throw UnimplementedError();

  @override
  Future<OnectaTokens> refresh(OnectaCredentials pCredentials, String pRefreshToken) =>
      throw UnimplementedError();

  @override
  Future<List<OnectaClim>> devices(String pAccessToken) async {
    reads++;

    return const [
      OnectaClim(deviceId: 'd', embeddedId: 'c', name: 'Chambre', on: true, roomTemp: 19),
    ];
  }

  @override
  Future<void> send(String pAccessToken, OnectaClim pClim, OnectaCommand pCommand) async {}
}

void main() {
  const vHost = '192.168.1.20';
  final vNow = DateTime(2026, 12, 1, 12);
  late Directory vFolder;
  late FakeDaikinLink vLink;
  late BackgroundFiles vFiles;

  setUp(() async {
    vFolder = Directory.systemTemp.createTempSync('home_runner_test');
    vFiles = BackgroundFiles(vFolder);
    vLink = FakeDaikinLink()
      ..names[vHost] = 'Salon'
      ..states[vHost] = FakeDaikinLink.coolingAt22();
    await FileAcStore(
      File('${vFolder.path}/climatisations.json'),
    ).save([const AcUnit(name: 'Salon', host: vHost, sensorName: 'Salon')]);
    await FileSensorStore(File('${vFolder.path}/capteurs.json')).save([
      Sensor(
        name: 'Salon',
        readings: [Reading(at: vNow.subtract(const Duration(hours: 1)), temp: 20, humidity: 50)],
      ),
    ]);
    await FilePlanStore(vFolder).save(
      const PlanSettings(
        rooms: [Room(acHost: vHost, targets: RoomTargets(eco: 19))],
      ),
    );
  });
  tearDown(() => vFolder.deleteSync(recursive: true));

  Future<void> coldReading() => vFiles.appendPending(
    pendingLine(
      'Salon',
      Reading(at: vNow.subtract(const Duration(minutes: 2)), temp: 15, humidity: 50),
    ),
  );

  test('appli fermée, le plan se sert des relevés en attente et commande la clim', () async {
    await coldReading();

    await PlanRunner(pFolder: vFolder, pLink: vLink).run(vNow);

    expect(vLink.written, hasLength(1));
    expect(vLink.written.single.$2.setpoint, '19.0');
    expect(await vFiles.peekPending(), hasLength(1));
  });

  test('appli ouverte, le service laisse l\'appli appliquer le plan', () async {
    await coldReading();
    await vFiles.markAppOpen(vNow.subtract(const Duration(minutes: 3)));

    final vAlerts = await PlanRunner(pFolder: vFolder, pLink: vLink).run(vNow);

    expect(vAlerts, isEmpty);
    expect(vLink.written, isEmpty);
  });

  test('un « absent » déposé par le widget lance l\'absence au tour suivant', () async {
    await NativeInbox(vFolder).post(NativeAction.away, vNow);

    await PlanRunner(pFolder: vFolder, pLink: vLink).run(vNow);

    final vSettings = await FilePlanStore(vFolder).load();
    expect(vSettings.vacation?.isActiveAt(vNow), isTrue);
    expect(vSettings.vacation?.until, DateTime(2026, 12, 2, 18));
  });

  test('appli ouverte, la demande reste dans la boîte pour l\'appli', () async {
    await vFiles.markAppOpen(vNow.subtract(const Duration(minutes: 3)));
    await NativeInbox(vFolder).post(NativeAction.away, vNow);

    await PlanRunner(pFolder: vFolder, pLink: vLink).run(vNow);

    expect(await NativeInbox(vFolder).take(), [NativeAction.away]);
  });

  test('un tour sans relevé récent ne commande rien', () async {
    await PlanRunner(pFolder: vFolder, pLink: vLink).run(vNow);

    expect(vLink.written, isEmpty);
  });

  group('poêle', () {
    late FakePelletLink vPellet;

    setUp(() async {
      vPellet = FakePelletLink()
        ..state = const PelletState(
          isOn: true,
          phase: PelletPhase.running,
          code: 7,
          roomC: 20,
          targetC: 21,
          powerLevel: 3,
        );
      await FilePelletStore(
        File('${vFolder.path}/poele.json'),
      ).save(const PelletStove(name: 'Poêle', host: '192.168.1.40', serial: 'S1', password: 'P1'));
    });

    Future<void> saveVacation() => FilePlanStore(vFolder).save(
      PlanSettings(
        rooms: const [Room(acHost: vHost, targets: RoomTargets(eco: 19))],
        vacation: VacationMode(
          from: vNow.subtract(const Duration(days: 2)),
          until: vNow.add(const Duration(days: 10)),
        ),
      ),
    );

    test('en vacances, appli fermée, le service éteint le poêle qui marche', () async {
      await saveVacation();

      await PlanRunner(pFolder: vFolder, pLink: vLink, pPelletLink: vPellet).run(vNow);

      expect(vPellet.powers, [false]);
    });

    test('hors vacances, le service laisse le poêle marcher', () async {
      await PlanRunner(pFolder: vFolder, pLink: vLink, pPelletLink: vPellet).run(vNow);

      expect(vPellet.powers, isEmpty);
    });

    test('poêle injoignable : rien n\'est envoyé et le tour continue', () async {
      await saveVacation();
      vPellet.fail = true;

      await PlanRunner(pFolder: vFolder, pLink: vLink, pPelletLink: vPellet).run(vNow);

      expect(vPellet.powers, isEmpty);
    });

    test('appli ouverte, le service ne touche pas au poêle', () async {
      await saveVacation();
      await vFiles.markAppOpen(vNow.subtract(const Duration(minutes: 3)));

      await PlanRunner(pFolder: vFolder, pLink: vLink, pPelletLink: vPellet).run(vNow);

      expect(vPellet.powers, isEmpty);
    });
  });

  group('clims Onecta en arrière-plan', () {
    Future<void> saveOnecta({required bool pOn, required Duration pAge}) =>
        FileOnectaStore(File('${vFolder.path}/onecta.json')).save(
          OnectaData(
            credentials: const OnectaCredentials(clientId: 'i', clientSecret: 's'),
            tokens: OnectaTokens(
              access: 'a',
              refresh: 'r',
              expiresAt: DateTime.now().add(const Duration(hours: 1)),
            ),
            clims: [OnectaClim(deviceId: 'd', embeddedId: 'c', name: 'Chambre', on: pOn)],
            lastPoll: DateTime.now().subtract(pAge),
          ),
        );

    test('une clim allumée est relue après un long délai, pas avant', () async {
      final vOnecta = _CountingOnecta();
      // Cinq heures dépassent l'écart de nuit (quatre heures) : le test ne dépend pas de l'heure.
      await saveOnecta(pOn: true, pAge: const Duration(hours: 5));
      final vRunner = PlanRunner(pFolder: vFolder, pLink: vLink, pOnectaLink: vOnecta);

      await vRunner.run(vNow);
      await vRunner.run(vNow);

      expect(vOnecta.reads, 1);
    });

    test('aucune clim allumée : aucune requête', () async {
      final vOnecta = _CountingOnecta();
      await saveOnecta(pOn: false, pAge: const Duration(hours: 5));

      await PlanRunner(pFolder: vFolder, pLink: vLink, pOnectaLink: vOnecta).run(vNow);

      expect(vOnecta.reads, 0);
    });

    test('lecture récente : aucune requête', () async {
      final vOnecta = _CountingOnecta();
      await saveOnecta(pOn: true, pAge: const Duration(minutes: 30));

      await PlanRunner(pFolder: vFolder, pLink: vLink, pOnectaLink: vOnecta).run(vNow);

      expect(vOnecta.reads, 0);
    });
  });
}
