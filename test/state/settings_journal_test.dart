import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/settings_kind.dart';
import 'package:home/logic/vacation.dart';
import 'package:home/state/ac_controller.dart';
import 'package:home/state/plan_controller.dart';
import 'package:home/state/sensors_controller.dart';
import 'package:home/storage/ac_store.dart';
import 'package:home/storage/plan_store.dart';
import 'package:home/storage/sensor_store.dart';
import 'package:home/storage/settings_journal.dart';

import '../support/fake_daikin.dart';

final _now = DateTime(2026, 11, 29, 10, 30, 5);

PlanController _plan(SettingsJournal pJournal) => PlanController(
  MemoryPlanStore(),
  AcController(MemoryAcStore(), FakeDaikinLink()),
  SensorsController(MemorySensorStore()),
  journal: pJournal,
);

void main() {
  test('un réglage changé entre au journal, les plus récents d\'abord', () async {
    final vJournal = MemorySettingsJournal(pNow: () => _now);
    final vPlan = _plan(vJournal);

    await vPlan.setHumidityAlertAt(65);
    await vPlan.setVacation(VacationMode(from: _now, until: _now.add(const Duration(days: 3))));

    final vEntries = await vJournal.entries();
    expect([for (final vEntry in vEntries) vEntry.message], ['vacation', 'humidityAlertAt']);
    expect(vEntries.first.topic, settingsTopic);
    expect(vEntries.first.at, _now);
  });

  test('enregistrer deux fois la même valeur ne journalise qu\'une fois', () async {
    final vJournal = MemorySettingsJournal(pNow: () => _now);
    final vPlan = _plan(vJournal);
    await vPlan.setHumidityAlertAt(65);
    await vJournal.clear();

    await vPlan.setHumidityAlertAt(65);

    expect(await vJournal.entries(), isEmpty);
  });

  test('sans journal, les réglages s\'enregistrent quand même', () async {
    final vPlan = PlanController(
      MemoryPlanStore(),
      AcController(MemoryAcStore(), FakeDaikinLink()),
      SensorsController(MemorySensorStore()),
    );

    await vPlan.setStoveColdBelow(15);

    expect(vPlan.stoveColdBelow, 15);
  });

  test('le fichier garde les lignes entre deux ouvertures, limitées en taille', () async {
    final vFolder = Directory.systemTemp.createTempSync('journal-reglages');
    addTearDown(() => vFolder.deleteSync(recursive: true));
    final vJournal = FileSettingsJournal(vFolder, pNow: () => _now);

    for (var vIndex = 0; vIndex < maxSettingsLines + 5; vIndex++) {
      await vJournal.add(SettingKind.rooms);
    }
    await vJournal.add(SettingKind.calendar);

    final vReopened = await FileSettingsJournal(vFolder).entries();
    expect(vReopened, hasLength(maxSettingsLines));
    expect(vReopened.first.message, 'calendar');

    await vJournal.clear();
    expect(await FileSettingsJournal(vFolder).entries(), isEmpty);
    await vJournal.clear();
  });

  test('un nom de réglage inconnu n\'est pas une clé', () {
    expect(settingKindNamed('rooms'), SettingKind.rooms);
    expect(settingKindNamed('autre'), isNull);
  });
}
