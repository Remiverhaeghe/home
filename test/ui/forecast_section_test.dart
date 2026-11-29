import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/ac_units.dart';
import 'package:home/logic/heating_costs.dart';
import 'package:home/logic/pellet.dart';
import 'package:home/logic/pellet_runs.dart';
import 'package:home/state/ac_controller.dart';
import 'package:home/state/pellet_controller.dart';
import 'package:home/storage/ac_runs_store.dart';
import 'package:home/storage/ac_store.dart';
import 'package:home/storage/pellet_runs_store.dart';
import 'package:home/storage/pellet_store.dart';
import 'package:home/ui/forecast_section.dart';

import '../support/fake_daikin.dart';
import '../support/fake_pellet.dart';
import '../support/localized.dart';

const _host = '192.168.1.20';

void main() {
  Future<AcController> ac({AcRuns runs = const AcRuns()}) async {
    final vAc = AcController(
      MemoryAcStore([const AcUnit(name: 'Salon', host: _host)]),
      FakeDaikinLink(),
      runsStore: MemoryAcRunsStore(runs),
    );
    await vAc.load();

    return vAc;
  }

  Future<void> show(
    WidgetTester pTester,
    AcController pAc,
    DateTime pNow, {
    PelletController? pPellet,
  }) => pTester.pumpWidget(
    localized(
      Scaffold(
        body: ForecastSection(ac: pAc, pellet: pPellet, now: pNow),
      ),
    ),
  );

  testWidgets('la dépense du mois est projetée à la fin du mois', (pTester) async {
    final vAc = await ac(
      runs: const AcRuns(
        logs: {
          _host: RunLog(minutesByDay: {'2026-12-01': 300, '2026-12-05': 300}),
        },
        kwByHost: {_host: 2.0},
        pricePerKwh: 0.2,
      ),
    );

    await show(pTester, vAc, DateTime(2026, 12, 7, 12));

    expect(find.textContaining('environ 19,08 € à la fin du mois'), findsOneWidget);
    expect(find.textContaining('4,00 € déjà dépensés en 6 jours'), findsOneWidget);
    expect(find.byKey(const Key('forecast-rough')), findsNothing);
  });

  testWidgets('en début de mois, l\'estimation est dite grossière', (pTester) async {
    final vAc = await ac(
      runs: const AcRuns(
        logs: {
          _host: RunLog(minutesByDay: {'2026-12-02': 300}),
        },
        kwByHost: {_host: 2.0},
        pricePerKwh: 0.2,
      ),
    );

    await show(pTester, vAc, DateTime(2026, 12, 3, 12));

    expect(find.byKey(const Key('forecast-rough')), findsOneWidget);
  });

  testWidgets('sans puissance ni prix, pas de prévision mais une explication', (pTester) async {
    final vAc = await ac();

    await show(pTester, vAc, DateTime(2026, 12, 7, 12));

    expect(find.byKey(const Key('forecast-none')), findsOneWidget);
    expect(find.byKey(const Key('forecast-line')), findsNothing);
  });

  testWidgets('un stock qui tient neuf jours déclenche le rappel de commande', (pTester) async {
    final vAc = await ac();
    final vPellet = PelletController(
      MemoryPelletStore(
        const PelletStove(name: 'Poêle', host: '192.168.1.60', serial: 'S', password: 'P'),
      ),
      FakePelletLink(),
      runsStore: MemoryPelletRunsStore(
        PelletRuns(
          minutesByDay: {for (var vDay = 1; vDay <= 7; vDay++) '2026-12-0$vDay': 120},
          kgPerHour: 1.5,
          bagKg: 15,
          stockBags: 2,
          stockAt: DateTime(2026, 12, 7),
        ),
      ),
    );
    await vPellet.load();

    await show(pTester, vAc, DateTime(2026, 12, 7, 12), pPellet: vPellet);

    expect(find.textContaining('9 jours d\'autonomie'), findsOneWidget);
  });
}
