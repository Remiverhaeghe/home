import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/house.dart';
import 'package:home/logic/plan_scenes.dart';
import 'package:home/state/ac_controller.dart';
import 'package:home/state/house_plan_controller.dart';
import 'package:home/state/plan_controller.dart';
import 'package:home/state/sensors_controller.dart';
import 'package:home/storage/ac_store.dart';
import 'package:home/storage/pause_store.dart';
import 'package:home/storage/plan_store.dart';
import 'package:home/storage/sensor_store.dart';
import 'package:home/storage/house_plan_store.dart';
import 'package:home/ui/dashboard_quick_block.dart';

import '../support/fake_daikin.dart';
import '../support/localized.dart';

void main() {
  const vHouse = House(places: {'a': SensorPlace(room: 'Salon', floor: 0, area: 20)});

  Future<HousePlanController> withScene() async {
    final vController = HousePlanController(MemoryHousePlanStore());
    await vController.load(seed: vHouse);
    await vController.saveScene('Salon', const PlanScene(name: 'Nuit', on: false));

    return vController;
  }

  testWidgets('sans rien de branché, le bloc ne montre rien', (pTester) async {
    await pTester.pumpWidget(
      localized(const Scaffold(body: DashboardQuickBlock(clock: DateTime.now))),
    );

    expect(find.byKey(const Key('dash-quick')), findsNothing);
  });

  testWidgets('tout éteindre et une scène de pièce passent par leurs commandes', (pTester) async {
    var vOff = 0;
    final vScenes = <String>[];
    await pTester.pumpWidget(
      localized(
        Scaffold(
          body: DashboardQuickBlock(
            clock: DateTime.now,
            housePlan: await withScene(),
            onAllOff: () async {
              vOff++;

              return 0;
            },
            onScene: (pRoom, pScene) async {
              vScenes.add('$pRoom/${pScene.name}');

              return 1;
            },
          ),
        ),
      ),
    );

    await pTester.tap(find.byKey(const Key('dash-quick-off')));
    await pTester.pump();
    expect(vOff, 1);
    expect(find.byType(SnackBar), findsNothing);

    await pTester.tap(find.byKey(const Key('dash-quick-scene-Salon-Nuit')));
    await pTester.pump();
    expect(vScenes, ['Salon/Nuit']);
    expect(find.text('1 appareil n\'a pas répondu.'), findsOneWidget);
  });

  testWidgets('une scène commune à deux pièces d\'un étage se joue d\'un geste', (pTester) async {
    const vTwo = House(
      places: {
        'a': SensorPlace(room: 'Salon', floor: 0, area: 20),
        'b': SensorPlace(room: 'Cuisine', floor: 0, area: 12),
        'c': SensorPlace(room: 'Chambre', floor: 1, area: 14),
      },
    );
    final vController = HousePlanController(MemoryHousePlanStore());
    await vController.load(seed: vTwo);
    for (final vRoom in ['Salon', 'Cuisine', 'Chambre']) {
      await vController.saveScene(vRoom, const PlanScene(name: 'Nuit', on: false));
    }
    final vPlayed = <String>[];
    await pTester.pumpWidget(
      localized(
        Scaffold(
          body: DashboardQuickBlock(
            clock: DateTime.now,
            housePlan: vController,
            onScene: (pRoom, pScene) async {
              vPlayed.add(pRoom);

              return 0;
            },
          ),
        ),
      ),
    );

    expect(find.byKey(const Key('dash-quick-floor-1-Nuit')), findsNothing);
    expect(find.text('Étage 0 · Nuit'), findsOneWidget);
    await pTester.tap(find.byKey(const Key('dash-quick-floor-0-Nuit')));
    await pTester.pump();

    expect(vPlayed, unorderedEquals(['Salon', 'Cuisine']));
  });

  testWidgets('Pause du plan : on choisit une durée, puis le bouton reprend la main', (
    pTester,
  ) async {
    final vNow = DateTime(2026, 12, 7, 14);
    final vStore = MemoryPauseStore();
    final vPlan = PlanController(
      MemoryPlanStore(),
      AcController(MemoryAcStore(), FakeDaikinLink()),
      SensorsController(MemorySensorStore()),
      pauseStore: vStore,
    );
    await pTester.pumpWidget(
      localized(
        Scaffold(
          body: DashboardQuickBlock(clock: () => vNow, plan: vPlan),
        ),
      ),
    );

    await pTester.tap(find.byKey(const Key('dash-quick-pause')));
    await pTester.pumpAndSettle();
    await pTester.tap(find.byKey(const Key('plan-pause-8')));
    await pTester.pumpAndSettle();

    expect(vStore.saved, DateTime(2026, 12, 7, 22));
    expect(find.text('Reprendre le plan (pause jusqu\'à 22:00)'), findsOneWidget);

    await pTester.tap(find.byKey(const Key('dash-quick-pause')));
    await pTester.pumpAndSettle();

    expect(vStore.saved, isNull);
    expect(find.text('Pause du plan'), findsOneWidget);
  });

  testWidgets('tout mettre en marche demande la consigne, la garde puis allume', (pTester) async {
    var vTarget = 21.0;
    final vRuns = <double>[];
    await pTester.pumpWidget(
      localized(
        Scaffold(
          body: DashboardQuickBlock(
            clock: DateTime.now,
            allOn: AllOnAction(
              run: (pValue) async {
                vRuns.add(pValue);

                return 0;
              },
              target: () => vTarget,
              saveTarget: (pValue) async => vTarget = pValue,
            ),
          ),
        ),
      ),
    );

    expect(find.textContaining('Tout en marche à 21'), findsOneWidget);
    await pTester.tap(find.byKey(const Key('dash-quick-on')));
    await pTester.pumpAndSettle();
    await pTester.tap(find.byKey(const Key('all-on-raise')));
    await pTester.pump();
    await pTester.tap(find.byKey(const Key('all-on-go')));
    await pTester.pumpAndSettle();

    expect(vTarget, 21.5);
    expect(vRuns, [21.5]);
  });

  testWidgets('tout mettre en marche annulé ne lance rien', (pTester) async {
    final vRuns = <double>[];
    await pTester.pumpWidget(
      localized(
        Scaffold(
          body: DashboardQuickBlock(
            clock: DateTime.now,
            allOn: AllOnAction(
              run: (pValue) async {
                vRuns.add(pValue);

                return 0;
              },
              target: () => 21,
            ),
          ),
        ),
      ),
    );

    await pTester.tap(find.byKey(const Key('dash-quick-on')));
    await pTester.pumpAndSettle();
    await pTester.tap(find.text('Annuler'));
    await pTester.pumpAndSettle();

    expect(vRuns, isEmpty);
  });
}
