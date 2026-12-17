import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/ac_units.dart';
import 'package:home/logic/heating_costs.dart';
import 'package:home/logic/heating_more.dart';
import 'package:home/logic/house.dart';
import 'package:home/logic/reading.dart';
import 'package:home/state/ac_controller.dart';
import 'package:home/state/house_controller.dart';
import 'package:home/state/sensors_controller.dart';
import 'package:home/storage/ac_runs_store.dart';
import 'package:home/storage/ac_store.dart';
import 'package:home/storage/house_store.dart';
import 'package:home/storage/season_store.dart';
import 'package:home/storage/sensor_store.dart';
import 'package:home/ui/heating_more_section.dart';

import '../support/fake_daikin.dart';
import '../support/localized.dart';

void main() {
  final vNow = DateTime(2026, 12, 7, 12);
  late MemorySeasonStore vStore;
  late List<(String, Uint8List)> vSaved;
  late AcController vAc;
  late HouseController vHouse;
  late SensorsController vSensors;

  Future<void> open(WidgetTester pTester, {SeasonData? pData}) async {
    pTester.view.physicalSize = const Size(1200, 4000);
    pTester.view.devicePixelRatio = 1;
    addTearDown(pTester.view.reset);
    vStore = MemorySeasonStore(pData ?? const SeasonData());
    vSaved = [];
    vAc = AcController(
      MemoryAcStore(const [AcUnit(name: 'Salon', host: 'a', sensorName: 'S1')]),
      FakeDaikinLink(),
      runsStore: MemoryAcRunsStore(
        const AcRuns(
          logs: {
            'a': RunLog(minutesByDay: {'2026-12-07': 120}),
          },
          kwByHost: {'a': 1.0},
          pricePerKwh: 0.5,
        ),
      ),
    );
    await vAc.load();
    vHouse = HouseController(
      MemoryHouseStore(const House().withPlace('S1', const SensorPlace(room: 'Salon'))),
    );
    await vHouse.load();
    final vStart = DateTime(2026, 12, 5, 8);
    vSensors = SensorsController(
      MemorySensorStore([
        Sensor(
          name: 'S1',
          readings: [
            Reading(at: vStart, temp: 20, humidity: 50),
            Reading(at: vStart.add(const Duration(minutes: 5)), temp: 20, humidity: 50),
            Reading(at: vStart.add(const Duration(minutes: 10)), temp: 18, humidity: 50),
          ],
        ),
      ]),
    );
    await vSensors.load();
    await pTester.pumpWidget(
      localized(
        Scaffold(
          body: SingleChildScrollView(
            child: HeatingMoreSection(
              ac: vAc,
              sensors: vSensors,
              house: vHouse,
              now: vNow,
              store: vStore,
              saveFile: (pName, pBytes) async {
                vSaved.add((pName, pBytes));

                return true;
              },
            ),
          ),
        ),
      ),
    );
    await pTester.pump();
    await pTester.pump();
  }

  testWidgets('le coût d\'un degré et les ouvertures de fenêtre sont montrés par pièce', (
    pTester,
  ) async {
    await open(pTester);

    expect(find.byKey(const Key('more-setpoint-Salon')), findsOneWidget);
    expect(pTester.widget<Text>(find.byKey(const Key('more-setpoint-Salon'))).data, '+0,07 €');
    expect(find.textContaining('1 ouverture de fenêtre repérée'), findsOneWidget);
  });

  testWidgets('la saison en cours est gardée, et comparée à la précédente quand elle existe', (
    pTester,
  ) async {
    await open(
      pTester,
      pData: const SeasonData(
        seasons: {'2025': SeasonRecord(days: 90, climHours: 300, stoveHours: 50, cost: 150)},
      ),
    );

    expect(vStore.saved.seasons['2026']!.climHours, 2);
    expect(find.byKey(const Key('more-season-now')), findsOneWidget);
    expect(find.text('2025-2026'), findsOneWidget);
    expect(pTester.widget<Text>(find.byKey(const Key('more-season-before'))).data, '150,00 €');
    expect(find.text('350,0 h sur 90 j relevés'), findsOneWidget);
    expect(pTester.widget<Text>(find.byKey(const Key('more-season-now'))).data, '1,00 €');
    expect(find.text('2,0 h sur 68 j relevés'), findsOneWidget);
  });

  testWidgets('sans saison précédente, pas de comparaison', (pTester) async {
    await open(pTester);

    expect(find.byKey(const Key('more-season-before')), findsNothing);
  });

  testWidgets('l\'objectif se règle, puis la fin de saison est projetée', (pTester) async {
    await open(pTester);
    expect(find.byKey(const Key('more-goal')), findsNothing);

    await pTester.tap(find.byKey(const Key('more-goal-set')));
    await pTester.pumpAndSettle();
    await pTester.enterText(find.byKey(const Key('goal-field')), '150');
    await pTester.tap(find.byKey(const Key('goal-save')));
    await pTester.pumpAndSettle();

    expect(vStore.saved.goal, 150);
    expect(find.textContaining('Objectif de 150,00 € : au rythme actuel'), findsOneWidget);

    await pTester.tap(find.byKey(const Key('more-goal-set')));
    await pTester.pumpAndSettle();
    await pTester.tap(find.byKey(const Key('goal-clear')));
    await pTester.pumpAndSettle();

    expect(vStore.saved.goal, isNull);
    expect(find.byKey(const Key('more-goal')), findsNothing);
  });

  testWidgets('renoncer à saisir un nombre garde l\'objectif', (pTester) async {
    await open(pTester, pData: const SeasonData(goal: 150));

    await pTester.tap(find.byKey(const Key('more-goal-set')));
    await pTester.pumpAndSettle();
    await pTester.enterText(find.byKey(const Key('goal-field')), 'abc');
    await pTester.tap(find.byKey(const Key('goal-save')));
    await pTester.pumpAndSettle();

    expect(vStore.saved.goal, 150);
  });

  testWidgets('un objectif dépassé est dit', (pTester) async {
    await open(pTester, pData: const SeasonData(goal: 0.5));

    expect(find.textContaining('dépassé : 1,00 € déjà dépensés'), findsOneWidget);
  });

  testWidgets('l\'export enregistre les heures de marche en CSV', (pTester) async {
    await open(pTester);

    await pTester.tap(find.byKey(const Key('more-export')));
    await pTester.pump();

    expect(vSaved.single.$1, 'chauffage.csv');
    final vText = utf8.decode(vSaved.single.$2);
    expect(vText, startsWith('date;appareil;heures_de_marche'));
    expect(vText, contains('2026-12-07;Salon;2,0'));
    expect(find.text('Fichier enregistré.'), findsOneWidget);
  });

  testWidgets('le bilan des saisons s\'enregistre en PDF quand une saison est gardée', (
    pTester,
  ) async {
    await open(pTester);

    await pTester.tap(find.byKey(const Key('more-season-pdf')));
    await pTester.pump();

    expect(vSaved.single.$1, 'home-saisons.pdf');
    expect(latin1.decode(vSaved.single.$2), contains('2026-2027'));
  });
}
