import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/off_peak.dart';
import 'package:home/state/ac_controller.dart';
import 'package:home/state/plan_controller.dart';
import 'package:home/state/sensors_controller.dart';
import 'package:home/storage/ac_store.dart';
import 'package:home/storage/plan_store.dart';
import 'package:home/storage/sensor_store.dart';

import '../support/fake_daikin.dart';

void main() {
  test('les heures creuses sont absentes au départ, se règlent et restent après un autre réglage', () async {
    final vStore = MemoryPlanStore();
    final vPlan = PlanController(
      vStore,
      AcController(MemoryAcStore(), FakeDaikinLink()),
      SensorsController(MemorySensorStore()),
    );
    expect(vPlan.offPeak, isNull);

    await vPlan.setOffPeak(OffPeak.common);
    expect(vPlan.offPeak, OffPeak.common);
    await vPlan.setHumidityAlertAt(65);
    await vPlan.setStoveColdBelow(15);
    expect(vStore.saved.offPeak, OffPeak.common);

    await vPlan.setOffPeak(null);
    expect(vPlan.offPeak, isNull);
  });

  group('fichier reglages-plan.json', () {
    late Directory vFolder;

    setUp(() => vFolder = Directory.systemTemp.createTempSync('home_plan_creuses'));
    tearDown(() => vFolder.deleteSync(recursive: true));

    test('les heures creuses sont écrites puis relues', () async {
      final vStore = FilePlanStore(vFolder);

      await vStore.save(const PlanSettings(offPeak: OffPeak.common));
      expect((await vStore.load()).offPeak, OffPeak.common);

      await vStore.save(const PlanSettings());
      expect((await vStore.load()).offPeak, isNull);
    });

    test('fichier abîmé ou plage invalide : aucune heure creuse', () async {
      final vStore = FilePlanStore(vFolder);

      for (final vContent in ['pas du json', '{"heuresCreuses": {"debut": 5, "fin": 5}}', '[1]']) {
        File('${vFolder.path}/reglages-plan.json').writeAsStringSync(vContent);
        expect((await vStore.load()).offPeak, isNull, reason: vContent);
      }
    });
  });
}
