import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/reading.dart';
import 'package:home/ui/readings_chart.dart';

import '../support/localized.dart';

final _start = DateTime(2026, 12, 1);

/// Trois jours de relevés toutes les 10 minutes : 18 à 22 °C selon l'heure, 45 à 55 % d'humidité.
List<Reading> _readings() => [
  for (var vStep = 0; vStep < 3 * 144; vStep++)
    Reading(
      at: _start.add(Duration(minutes: 10 * vStep)),
      temp: 20 + 2 * ((vStep % 144) < 72 ? -1 : 1) * 0.5 + (vStep % 144) / 144,
      humidity: 50 + (vStep % 10) / 2,
    ),
];

void main() {
  Future<void> open(WidgetTester pTester, {List<Reading> pOutdoor = const []}) async {
    pTester.view.physicalSize = const Size(1200, 3000);
    pTester.view.devicePixelRatio = 1;
    addTearDown(pTester.view.reset);
    await pTester.pumpWidget(
      localized(
        Scaffold(
          body: SingleChildScrollView(
            child: ReadingsChart(readings: _readings(), outdoor: pOutdoor),
          ),
        ),
      ),
    );
  }

  testWidgets('montre le bilan de la période et invite à toucher la courbe', (pTester) async {
    await open(pTester);

    expect(find.byKey(const Key('readings-chart-temp-stats')), findsOneWidget);
    expect(find.byKey(const Key('readings-chart-humidity-stats')), findsOneWidget);
    final vHumidity = pTester
        .widget<Text>(find.byKey(const Key('readings-chart-humidity-stats')))
        .data!;
    expect(vHumidity, contains('min 50 %'));
    expect(vHumidity, contains('max 55 %'));
    final vReadout = pTester.widget<Text>(find.byKey(const Key('readings-chart-readout'))).data!;
    expect(vReadout, 'Touche la courbe pour lire une valeur.');
  });

  testWidgets('toucher la courbe lit une valeur', (pTester) async {
    await open(pTester);

    await pTester.tap(find.byType(CustomPaint).last);
    await pTester.pump();

    final vReadout = pTester.widget<Text>(find.byKey(const Key('readings-chart-readout'))).data!;
    expect(vReadout, contains('°C'));
    expect(vReadout, contains('%'));
  });

  testWidgets('changer de durée garde la courbe, 24 h comprise', (pTester) async {
    await open(pTester);

    await pTester.tap(find.byKey(const Key('chart-span-day')));
    await pTester.pump();

    expect(find.byKey(const Key('readings-chart-temp-stats')), findsOneWidget);
    expect(find.byKey(const Key('readings-chart-none')), findsNothing);
  });

  testWidgets('la température extérieure ne se propose que si elle existe', (pTester) async {
    await open(pTester);
    expect(find.byKey(const Key('chart-outdoor')), findsNothing);

    await open(pTester, pOutdoor: _readings());
    expect(find.byKey(const Key('chart-outdoor')), findsOneWidget);
    await pTester.tap(find.byKey(const Key('chart-outdoor')));
    await pTester.pump();
    expect(find.byKey(const Key('readings-chart-temp-stats')), findsOneWidget);
  });

  testWidgets('un pincement zoome la courbe, « Tout voir » revient à la fenêtre entière', (
    pTester,
  ) async {
    await open(pTester);
    expect(find.byKey(const Key('chart-zoom-reset')), findsNothing);

    final vCenter = pTester.getCenter(find.byType(CustomPaint).last);
    final vFirst = await pTester.startGesture(vCenter - const Offset(40, 0), pointer: 1);
    final vSecond = await pTester.startGesture(vCenter + const Offset(40, 0), pointer: 2);
    await vFirst.moveBy(const Offset(-60, 0));
    await vSecond.moveBy(const Offset(60, 0));
    await pTester.pump();
    await vFirst.up();
    await vSecond.up();
    await pTester.pump();

    expect(find.byKey(const Key('chart-zoom-reset')), findsOneWidget);

    await pTester.tap(find.byKey(const Key('chart-zoom-reset')));
    await pTester.pump();

    expect(find.byKey(const Key('chart-zoom-reset')), findsNothing);
  });

  testWidgets('un extérieur très froid prend sa propre échelle, annoncée sous la courbe', (
    pTester,
  ) async {
    final vCold = [
      for (final vReading in _readings())
        Reading(at: vReading.at, temp: vReading.temp - 35, humidity: 80),
    ];
    await open(pTester, pOutdoor: vCold);
    await pTester.tap(find.byKey(const Key('chart-outdoor')));
    await pTester.pump();

    expect(find.byKey(const Key('readings-chart-outdoor-scale')), findsOneWidget);

    await open(pTester, pOutdoor: _readings());
    await pTester.tap(find.byKey(const Key('chart-outdoor')));
    await pTester.pump();

    expect(find.byKey(const Key('readings-chart-outdoor-scale')), findsNothing);
  });

  testWidgets('trop peu de relevés : le dit', (pTester) async {
    pTester.view.physicalSize = const Size(1200, 3000);
    pTester.view.devicePixelRatio = 1;
    addTearDown(pTester.view.reset);
    await pTester.pumpWidget(
      localized(
        Scaffold(
          body: ReadingsChart(readings: [Reading(at: _start, temp: 20, humidity: 50)]),
        ),
      ),
    );

    expect(find.byKey(const Key('readings-chart-none')), findsOneWidget);
  });

  testWidgets('la note de la clim apparaît quand elle comble des trous', (pTester) async {
    pTester.view.physicalSize = const Size(1200, 3000);
    pTester.view.devicePixelRatio = 1;
    addTearDown(pTester.view.reset);
    final vClim = [
      for (var vStep = 0; vStep < 20; vStep++)
        Reading(
          at: _start.add(Duration(days: 3, hours: vStep)),
          temp: 17 + vStep / 10,
          humidity: 0,
        ),
    ];

    await pTester.pumpWidget(
      localized(
        Scaffold(
          body: SingleChildScrollView(
            child: ReadingsChart(readings: _readings(), clim: vClim),
          ),
        ),
      ),
    );
    await pTester.tap(find.byKey(const Key('chart-span-all')));
    await pTester.pump();

    expect(find.byKey(const Key('readings-chart-clim-note')), findsOneWidget);
  });

  testWidgets('sans clim, pas de note', (pTester) async {
    await open(pTester);

    expect(find.byKey(const Key('readings-chart-clim-note')), findsNothing);
  });
}
