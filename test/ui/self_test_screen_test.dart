import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/l10n/gen/app_localizations.dart';
import 'package:home/logic/ac_units.dart';
import 'package:home/logic/pellet.dart';
import 'package:home/logic/read_health.dart';
import 'package:home/logic/relay.dart';
import 'package:home/logic/self_test.dart';
import 'package:home/state/ac_controller.dart';
import 'package:home/state/pellet_controller.dart';
import 'package:home/state/relay_controller.dart';
import 'package:home/storage/ac_store.dart';
import 'package:home/storage/background_files.dart';
import 'package:home/storage/detail_log.dart';
import 'package:home/storage/pellet_store.dart';
import 'package:home/storage/relay_store.dart';
import 'package:home/ui/self_test_checks.dart';
import 'package:home/ui/self_test_screen.dart';

import '../support/fake_background.dart';
import '../support/fake_daikin.dart';
import '../support/fake_link.dart';
import '../support/fake_pellet.dart';
import '../support/fake_relay.dart';
import '../support/localized.dart';

const _stove = PelletStove(name: 'Poêle', host: '192.168.1.60', serial: 'S', password: 'P');
const _ac = AcUnit(name: 'Salon', host: '192.168.1.20');
const _garage = RelayButton(name: 'Garage', host: '192.168.1.40', kind: RelayKind.garage);

void main() {
  final vNow = DateTime(2026, 11, 29, 12);
  final vTexts = lookupAppLocalizations(const Locale('fr'));
  late Directory vFolder;
  late BackgroundFiles vFiles;
  late FakeBackgroundControl vBackground;
  late FakeDaikinLink vDaikin;
  late FakePelletLink vStoveLink;
  late FakeRelayLink vRelayLink;

  setUp(() {
    vFolder = Directory.systemTemp.createTempSync('home_self_test');
    vFiles = BackgroundFiles(vFolder);
    vBackground = FakeBackgroundControl()
      ..running = true
      ..ignoringBattery = true;
    vDaikin = FakeDaikinLink()
      ..names['192.168.1.20'] = 'Salon'
      ..states['192.168.1.20'] = FakeDaikinLink.coolingAt22();
    vStoveLink = FakePelletLink();
    vRelayLink = FakeRelayLink();
  });
  tearDown(() => vFolder.deleteSync(recursive: true));

  Future<List<SelfTestCheck>> checks({
    Future<String> Function()? pNetwork,
    FakeTp357Link? pLink,
    bool pEverything = true,
  }) async {
    final vAc = AcController(MemoryAcStore([_ac]), vDaikin);
    await vAc.load();
    final vPellet = PelletController(MemoryPelletStore(_stove), vStoveLink);
    await vPellet.load();
    final vRelays = RelayController(MemoryRelayStore([_garage]), vRelayLink);
    await vRelays.load();

    return buildSelfTestChecks(
      vTexts,
      background: vBackground,
      files: vFiles,
      link: pLink,
      ac: pEverything ? vAc : null,
      pellet: pEverything ? vPellet : null,
      relays: pEverything ? vRelays : null,
      localNetwork: pNetwork ?? () async => 'granted',
      clock: () => vNow,
      bluetoothWait: const Duration(milliseconds: 200),
    );
  }

  test('quand tout va bien, tout est bon et les relais ne sont jamais essayés', () async {
    await vFiles.saveHealth(
      const ReadHealth().record('Salon', vNow.subtract(const Duration(minutes: 5)), pOk: true),
    );

    final vOutcomes = await runSelfTest(await checks());

    final vTally = tallyOutcomes(vOutcomes);
    expect(vTally[CheckState.ok], 6);
    expect(vTally[CheckState.skipped], 1);
    expect(vOutcomes.last.result.detail, contains('1 relais enregistré(s), non essayés'));
    expect(vRelayLink.pulses, isEmpty);
  });

  test('quand tout va mal, chaque panne a son verdict et son conseil', () async {
    vBackground
      ..running = false
      ..ignoringBattery = false;
    vDaikin.unreachable.add('192.168.1.20');
    vStoveLink.fail = true;

    final vOutcomes = await runSelfTest(await checks(pNetwork: () async => 'denied'));

    expect(vOutcomes.map((pOutcome) => pOutcome.result.state), [
      CheckState.failed,
      CheckState.warning,
      CheckState.warning,
      CheckState.warning,
      CheckState.failed,
      CheckState.failed,
      CheckState.skipped,
    ]);
    expect(vOutcomes[0].result.detail, contains('Réactive le suivi'));
    expect(vOutcomes[2].result.detail, contains('Réponse d\'Android : denied'));
    expect(vOutcomes[3].result.detail, 'Aucun relevé en arrière-plan pour l\'instant.');
  });

  test('un relevé de plus de 20 minutes met le suivi en retard', () async {
    await vFiles.saveHealth(
      const ReadHealth().record('Salon', vNow.subtract(const Duration(minutes: 45)), pOk: true),
    );

    final vOutcomes = await runSelfTest(await checks(pEverything: false));

    expect(vOutcomes.last.result.state, CheckState.warning);
    expect(vOutcomes.last.result.detail, 'Il y a 45 min : le suivi est en retard.');
  });

  test('sans clim ni poêle ni relais, ces vérifications n\'existent pas', () async {
    final vList = await checks(pEverything: false);

    expect(vList.map((pCheck) => pCheck.title), [
      'Service d\'arrière-plan',
      'Économie de batterie',
      'Accès au réseau local',
      'Dernier relevé en arrière-plan',
    ]);
  });

  test('les clims sont relues une seule fois pour toutes', () async {
    final vTwo = AcController(
      MemoryAcStore([_ac, const AcUnit(name: 'Chambre', host: '192.168.1.21')]),
      vDaikin,
    );
    await vTwo.load();
    vDaikin
      ..names['192.168.1.21'] = 'Chambre'
      ..states['192.168.1.21'] = FakeDaikinLink.coolingAt22();

    final vOutcomes = await runSelfTest(
      buildSelfTestChecks(vTexts, ac: vTwo, localNetwork: () async => 'granted'),
    );

    expect(vOutcomes.where((pOutcome) => pOutcome.title.startsWith('Clim ')), hasLength(2));
    expect(
      vOutcomes
          .where((pOutcome) => pOutcome.title.startsWith('Clim '))
          .every((pOutcome) => pOutcome.result.state == CheckState.ok),
      isTrue,
    );
  });

  test('un capteur vu en Bluetooth est bon, aucun en 8 secondes est à surveiller', () async {
    final vLink = FakeTp357Link();
    final vRun = runSelfTest(await checks(pLink: vLink, pEverything: false));
    await Future<void>.delayed(const Duration(milliseconds: 50));
    vLink.devices.add((id: 'B5D0', name: 'TP357S'));
    final vSeen = (await vRun).firstWhere((pOutcome) => pOutcome.title == 'Bluetooth');
    expect(vSeen.result.state, CheckState.ok);

    final vSilent = await runSelfTest(await checks(pLink: FakeTp357Link(), pEverything: false));
    final vNone = vSilent.firstWhere((pOutcome) => pOutcome.title == 'Bluetooth');
    expect(vNone.result.state, CheckState.warning);
    expect(vNone.result.detail, startsWith('Aucun capteur vu en 0 s'));
  });

  testWidgets('l\'écran lance l\'essai, montre chaque verdict et l\'écrit dans le journal', (
    pTester,
  ) async {
    final vJournal = MemoryDetailLog(pNow: () => vNow, on: true);
    await pTester.pumpWidget(
      localized(
        SelfTestScreen(
          detail: vJournal,
          checks: [
            SelfTestCheck(
              title: 'Service',
              run: () async => const CheckResult(CheckState.ok, 'Le service tourne.'),
            ),
            SelfTestCheck(
              title: 'Clim Salon',
              run: () async => const CheckResult(CheckState.failed, 'Elle ne répond pas.'),
            ),
          ],
        ),
      ),
    );
    expect(find.byKey(const Key('self-test-summary')), findsNothing);

    await pTester.tap(find.byKey(const Key('self-test-run')));
    await pTester.pumpAndSettle();

    expect(find.text('Le service tourne.'), findsOneWidget);
    expect(find.text('Elle ne répond pas.'), findsOneWidget);
    expect(find.text('1 bon(s), 0 à surveiller, 1 en échec'), findsOneWidget);
    expect(find.text('Relancer l\'essai'), findsOneWidget);
    expect(vJournal.text, contains('[test] essai complet : 2 vérification(s)'));
    expect(vJournal.text, contains('[test] Clim Salon : en échec'));
  });
}
