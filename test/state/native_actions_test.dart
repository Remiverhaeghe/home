import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/ac_units.dart';
import 'package:home/logic/native_action.dart';
import 'package:home/logic/vacation.dart';
import 'package:home/state/ac_controller.dart';
import 'package:home/state/native_actions.dart';
import 'package:home/state/plan_controller.dart';
import 'package:home/state/sensors_controller.dart';
import 'package:home/storage/ac_store.dart';
import 'package:home/storage/background_files.dart';
import 'package:home/storage/native_inbox.dart';
import 'package:home/storage/plan_store.dart';
import 'package:home/storage/sensor_store.dart';

import '../support/fake_daikin.dart';

void main() {
  final vNow = DateTime(2026, 12, 7, 18, 30);
  late Directory vFolder;
  late NativeInbox vInbox;
  late PlanController vPlan;

  setUp(() async {
    vFolder = Directory.systemTemp.createTempSync('home_native_actions');
    vInbox = NativeInbox(vFolder);
    vPlan = PlanController(
      MemoryPlanStore(),
      AcController(MemoryAcStore(), FakeDaikinLink()),
      SensorsController(MemorySensorStore()),
    );
    await vPlan.load();
  });
  tearDown(() => vFolder.deleteSync(recursive: true));

  Future<NativeAction?> apply() => applyNativeActions(pInbox: vInbox, pPlan: vPlan, pNow: vNow);

  test('sans demande, le plan ne bouge pas', () async {
    expect(await apply(), isNull);
    expect(vPlan.vacation, isNull);
  });

  test('« absent » lance l\'absence jusqu\'au lendemain soir', () async {
    await vInbox.post(NativeAction.away, vNow);

    expect(await apply(), NativeAction.away);
    expect(vPlan.vacation?.until, DateTime(2026, 12, 8, 18));
    expect(vPlan.vacation?.isActiveAt(vNow), isTrue);
  });

  test('« retour » annule l\'absence en cours', () async {
    await vPlan.setVacation(VacationMode(from: vNow, until: vNow.add(const Duration(days: 5))));
    await vInbox.post(NativeAction.back, vNow);

    expect(await apply(), NativeAction.back);
    expect(vPlan.vacation, isNull);
  });

  test('« absent » puis « retour » déposés avant la lecture : la maison reste normale', () async {
    await vInbox.post(NativeAction.away, vNow);
    await vInbox.post(NativeAction.back, vNow);

    await apply();

    expect(vPlan.vacation, isNull);
  });

  test('« éteindre les clims » éteint celles qui marchent', () async {
    const vHost = '192.168.1.20';
    final vLink = FakeDaikinLink()
      ..names[vHost] = 'Salon'
      ..states[vHost] = FakeDaikinLink.coolingAt22();
    final vAc = AcController(MemoryAcStore([const AcUnit(name: 'Salon', host: vHost)]), vLink);
    await vAc.load();
    final vPlanWithAc = PlanController(
      MemoryPlanStore(),
      vAc,
      SensorsController(MemorySensorStore()),
    );
    await vPlanWithAc.load();
    await vInbox.post(NativeAction.acOff, vNow);

    expect(
      await applyNativeActions(pInbox: vInbox, pPlan: vPlanWithAc, pNow: vNow),
      NativeAction.acOff,
    );

    expect(vLink.written.single.$2.power, isFalse);
    expect(vPlanWithAc.vacation, isNull);
  });

  test('« aération » lance le rappel pour la durée réglée', () async {
    final vFiles = BackgroundFiles(vFolder);
    await vInbox.post(NativeAction.airing, vNow);

    await applyNativeActions(pInbox: vInbox, pPlan: vPlan, pNow: vNow, pFiles: vFiles);

    expect(await vFiles.airingUntil(), isNotNull);
    expect((await vFiles.airingUntil())!.isAfter(vNow), isTrue);
  });

  test('« éteindre » avec « absent » : l\'absence est aussi appliquée', () async {
    await vInbox.post(NativeAction.away, vNow);
    await vInbox.post(NativeAction.acOff, vNow);

    await apply();

    expect(vPlan.vacation?.isActiveAt(vNow), isTrue);
  });
}
