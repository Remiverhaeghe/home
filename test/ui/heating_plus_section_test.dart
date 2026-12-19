import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/ac_units.dart';
import 'package:home/logic/comfort.dart';
import 'package:home/logic/heating_costs.dart';
import 'package:home/logic/jalon_meters.dart';
import 'package:home/logic/plan.dart';
import 'package:home/logic/reading.dart';
import 'package:home/state/ac_controller.dart';
import 'package:home/state/plan_controller.dart';
import 'package:home/state/sensors_controller.dart';
import 'package:home/storage/ac_runs_store.dart';
import 'package:home/storage/ac_store.dart';
import 'package:home/storage/jalon_meters_store.dart';
import 'package:home/storage/plan_store.dart';
import 'package:home/storage/sensor_store.dart';
import 'package:home/ui/heating_plus_section.dart';

import '../support/fake_daikin.dart';
import '../support/localized.dart';

const _host = '192.168.1.20';

// Lundi 7 décembre 2026, midi.
final _now = DateTime(2026, 12, 7, 12);

Reading _at(DateTime pAt, double pTemp) => Reading(at: pAt, temp: pTemp, humidity: 50);

/// Dimanche 6 : 13 relevés dans la plage de confort, à 21 °C. Lundi 7 : une montée de 17 à 20 °C
/// en une heure, qui donne le temps de chauffe.
List<Reading> _readings() => [
  for (var vIndex = 0; vIndex < 13; vIndex++)
    _at(DateTime(2026, 12, 6, 8).add(Duration(minutes: 30 * vIndex)), 21),
  for (var vIndex = 0; vIndex <= 6; vIndex++)
    _at(DateTime(2026, 12, 7, 5).add(Duration(minutes: 10 * vIndex)), 17 + 0.5 * vIndex),
];

void main() {
  late MemoryAcRunsStore vRunsStore;
  late AcController vAc;
  late PlanController vPlan;
  late SensorsController vSensors;
  late MemoryPlanStore vPlanStore;

  Future<void> build({
    AcRuns pRuns = const AcRuns(),
    List<Reading>? pReadings,
    bool pRoom = true,
  }) async {
    vRunsStore = MemoryAcRunsStore(pRuns);
    vAc = AcController(
      MemoryAcStore([const AcUnit(name: 'Salon', host: _host, sensorName: 'S1')]),
      FakeDaikinLink(),
      runsStore: vRunsStore,
    );
    await vAc.load();
    vSensors = SensorsController(
      MemorySensorStore([Sensor(name: 'S1', readings: pReadings ?? _readings())]),
    );
    await vSensors.load();
    vPlanStore = MemoryPlanStore(
      PlanSettings(
        rooms: [if (pRoom) const Room(acHost: _host, schedule: defaultSchedule)],
      ),
    );
    vPlan = PlanController(vPlanStore, vAc, vSensors);
    await vPlan.load();
  }

  Future<void> open(
    WidgetTester pTester, {
    JalonMetersStore? pMeters,
    Future<String?> Function()? pPick,
  }) async {
    pTester.view.physicalSize = const Size(1200, 3000);
    pTester.view.devicePixelRatio = 1;
    addTearDown(pTester.view.reset);
    await pTester.pumpWidget(
      localized(
        Scaffold(
          body: SingleChildScrollView(
            child: HeatingPlusSection(
              ac: vAc,
              plan: vPlan,
              sensors: vSensors,
              now: _now,
              meters: pMeters,
              pickFile: pPick ?? () async => null,
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('l\'heure de départ et le score de confort viennent des relevés de la pièce', (
    pTester,
  ) async {
    await build();

    await open(pTester);

    final vStart = pTester.widget<Text>(find.byKey(const Key('plus-start-S1'))).data!;
    expect(vStart, contains('lancer à 05:40'));
    expect(vStart, contains('à 07:00'));
    expect(find.text('S1 : 100 % du temps dans la plage voulue'), findsOneWidget);
  });

  testWidgets('sans montée mesurée ni assez de relevés, rien n\'est inventé', (pTester) async {
    await build(pReadings: [_at(DateTime(2026, 12, 7, 6), 20)]);

    await open(pTester);

    expect(find.byKey(const Key('plus-start-none')), findsOneWidget);
    expect(find.byKey(const Key('plus-score-none')), findsOneWidget);
  });

  testWidgets('sans pièce au planning, ni départ ni score', (pTester) async {
    await build(pRoom: false);

    await open(pTester);

    expect(find.byKey(const Key('plus-start-none')), findsOneWidget);
    expect(find.byKey(const Key('plus-score-none')), findsOneWidget);
  });

  testWidgets('la facture du mois dernier se compare à l\'estimation', (pTester) async {
    await build(
      pRuns: const AcRuns(
        logs: {
          _host: RunLog(minutesByDay: {'2026-11-10': 600}),
        },
        kwByHost: {_host: 1},
        pricePerKwh: 0.5,
        bills: {'2026-11': 8},
      ),
    );

    await open(pTester);

    expect(find.textContaining('facture 8,00 € pour 5,00 € estimés (+60 %)'), findsOneWidget);
  });

  testWidgets('sans estimation possible, le dit', (pTester) async {
    await build();

    await open(pTester);

    expect(find.byKey(const Key('plus-bill-none')), findsOneWidget);
    expect(find.byKey(const Key('plus-bill')), findsNothing);
  });

  testWidgets('saisir une facture la range, la retirer l\'efface', (pTester) async {
    await build();
    await open(pTester);

    await pTester.tap(find.byKey(const Key('plus-bill-enter')));
    await pTester.pumpAndSettle();
    await pTester.enterText(find.byKey(const Key('bill-field')), '82,5');
    await pTester.tap(find.byKey(const Key('bill-save')));
    await pTester.pumpAndSettle();

    expect(vAc.runs.bills, {'2026-11': 82.5});
    expect(vRunsStore.saved.bills, {'2026-11': 82.5});

    await pTester.tap(find.byKey(const Key('plus-bill-enter')));
    await pTester.pumpAndSettle();
    await pTester.tap(find.byKey(const Key('bill-clear')));
    await pTester.pumpAndSettle();

    expect(vAc.runs.bills, isEmpty);
  });

  testWidgets('un montant illisible ne change rien', (pTester) async {
    await build();
    await open(pTester);

    await pTester.tap(find.byKey(const Key('plus-bill-enter')));
    await pTester.pumpAndSettle();
    await pTester.enterText(find.byKey(const Key('bill-field')), 'beaucoup');
    await pTester.tap(find.byKey(const Key('bill-save')));
    await pTester.pumpAndSettle();

    expect(vAc.runs.bills, isEmpty);
  });

  testWidgets('le week-end tranquille se décide et se retire', (pTester) async {
    await build();
    await open(pTester);
    expect(find.byKey(const Key('plus-weekend-clear')), findsNothing);
    expect(find.textContaining('suit le planning ordinaire'), findsOneWidget);

    await pTester.tap(find.byKey(const Key('plus-weekend-set')));
    await pTester.pumpAndSettle();

    expect(vPlan.calendar.overrides.keys, [DateTime(2026, 12, 12), DateTime(2026, 12, 13)]);
    expect(find.textContaining('suit le planning d\'un jour de repos'), findsOneWidget);

    await pTester.tap(find.byKey(const Key('plus-weekend-clear')));
    await pTester.pumpAndSettle();

    expect(vPlan.calendar.overrides, isEmpty);
    expect(find.textContaining('suit le planning ordinaire'), findsOneWidget);
  });

  testWidgets('la fin de mois dit ce qu\'il reste par jour', (pTester) async {
    await build(
      pRuns: const AcRuns(
        logs: {
          _host: RunLog(minutesByDay: {'2026-12-07': 600}),
        },
        kwByHost: {_host: 1},
        pricePerKwh: 0.5,
        monthlyBudget: 100,
      ),
    );

    await open(pTester);

    expect(find.textContaining('3,80 € par jour pendant 25 jours'), findsOneWidget);
    expect(find.text('Au rythme actuel, le budget est tenu.'), findsOneWidget);
  });

  testWidgets('au rythme actuel le budget saute : l\'économie à faire est dite', (pTester) async {
    await build(
      pRuns: const AcRuns(
        logs: {
          _host: RunLog(minutesByDay: {'2026-12-07': 600}),
        },
        kwByHost: {_host: 1},
        pricePerKwh: 0.5,
        monthlyBudget: 10,
      ),
    );

    await open(pTester);

    expect(find.textContaining('il faudrait économiser'), findsOneWidget);
  });

  testWidgets('une clim plus lue depuis longtemps est signalée', (pTester) async {
    await build(
      pRuns: AcRuns(logs: {_host: RunLog(lastAt: _now.subtract(const Duration(hours: 20)))}),
    );

    await open(pTester);

    expect(find.byKey(const Key('plus-stale')), findsOneWidget);
    expect(find.textContaining('Salon : plus de lecture'), findsOneWidget);
  });

  testWidgets('une clim lue récemment n\'est pas signalée', (pTester) async {
    await build(
      pRuns: AcRuns(logs: {_host: RunLog(lastAt: _now.subtract(const Duration(hours: 1)))}),
    );

    await open(pTester);

    expect(find.byKey(const Key('plus-stale')), findsNothing);
  });

  testWidgets('le compteur de Jalon donne la consommation réelle du mois dernier', (pTester) async {
    await build(pRuns: const AcRuns(pricePerKwh: 0.2));
    final vStore = MemoryJalonMetersStore([
      MeterPoint(date: DateTime(2026, 10, 28), value: 1000),
      MeterPoint(date: DateTime(2026, 12, 2), value: 1350),
    ]);

    await open(pTester, pMeters: vStore);
    await pTester.pump();

    final vLine = pTester.widget<Text>(find.byKey(const Key('plus-meter'))).data!;
    expect(vLine, contains('300 kWh'));
    expect(vLine, contains('60,00'));
  });

  testWidgets('sans prix du kWh, seule la consommation du compteur est dite', (
    pTester,
  ) async {
    await build();
    final vStore = MemoryJalonMetersStore([
      MeterPoint(date: DateTime(2026, 10, 28), value: 1000),
      MeterPoint(date: DateTime(2026, 12, 2), value: 1350),
    ]);
    await open(pTester, pMeters: vStore);
    await pTester.pump();
    expect(pTester.widget<Text>(find.byKey(const Key('plus-meter'))).data, endsWith('300 kWh.'));
  });

  testWidgets('un mois mal couvert par les relevés est dit sans chiffre', (pTester) async {
    await build();
    await open(
      pTester,
      pMeters: MemoryJalonMetersStore([
        MeterPoint(date: DateTime(2026, 11, 10), value: 1000),
        MeterPoint(date: DateTime(2026, 12, 2), value: 1100),
      ]),
    );
    await pTester.pump();
    expect(
      pTester.widget<Text>(find.byKey(const Key('plus-meter'))).data,
      contains('ne couvrent pas tout le mois'),
    );
  });

  testWidgets('lire le compteur de Jalon range les relevés, un autre fichier est refusé', (
    pTester,
  ) async {
    await build(pRuns: const AcRuns(pricePerKwh: 0.2));
    final vStore = MemoryJalonMetersStore();
    var vText = 'pas un export';
    await open(pTester, pMeters: vStore, pPick: () async => vText);
    expect(find.byKey(const Key('plus-meter')), findsNothing);

    await pTester.tap(find.byKey(const Key('plus-meter-import')));
    await pTester.pumpAndSettle();
    expect(find.textContaining('n\'est pas un export de compteurs'), findsOneWidget);
    expect(vStore.saved, isEmpty);

    vText = jsonEncode({
      'format': 'jalon-compteurs',
      'version': 1,
      'meters': [
        {
          'kind': 'electricity',
          'readings': [
            {'date': '2026-10-28', 'value': 1000},
            {'date': '2026-12-02', 'value': 1350},
          ],
        },
      ],
    });
    await pTester.pump(const Duration(seconds: 6));
    await pTester.tap(find.byKey(const Key('plus-meter-import')));
    await pTester.pumpAndSettle();

    expect(vStore.saved, hasLength(2));
    expect(find.byKey(const Key('plus-meter')), findsOneWidget);
  });
}
