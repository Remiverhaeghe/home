import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/reading.dart';
import 'package:home/state/drying_controller.dart';
import 'package:home/storage/drying_store.dart';
import 'package:home/ui/drying_section.dart';

import '../support/localized.dart';

final _now = DateTime(2026, 12, 10, 9);

List<Reading> _days(double Function(int pDay) pHumidity) => [
  for (var vDay = 1; vDay <= 9; vDay++)
    for (var vHour = 0; vHour < 24; vHour += 3)
      Reading(at: DateTime(2026, 12, vDay, vHour), temp: 18, humidity: pHumidity(vDay)),
];

void main() {
  late MemoryDryingStore vStore;
  late DryingController vController;

  Future<void> open(
    WidgetTester pTester,
    List<Reading> pReadings, {
    Map<String, DateTime>? pWatched,
  }) async {
    vStore = MemoryDryingStore(pWatched);
    vController = DryingController(vStore);
    await vController.load();
    await pTester.pumpWidget(
      localized(
        Scaffold(
          body: DryingSection(
            room: 'Salon',
            readings: pReadings,
            controller: vController,
            now: _now,
          ),
        ),
      ),
    );
  }

  testWidgets('sans suivi, la section propose de le lancer, et le lancer le range', (
    pTester,
  ) async {
    await open(pTester, const []);

    expect(find.byKey(const Key('drying-off')), findsOneWidget);

    await pTester.tap(find.byKey(const Key('drying-start')));
    await pTester.pumpAndSettle();

    expect(vStore.saved['Salon'], _now);
    expect(find.byKey(const Key('drying-since')), findsOneWidget);
    expect(find.textContaining('au moins 4 jours complets'), findsOneWidget);
  });

  testWidgets('une humidité qui baisse est dite avec son rythme et sa limite', (pTester) async {
    await open(
      pTester,
      _days((pDay) => 80 - 2.0 * pDay),
      pWatched: {'Salon': DateTime(2026, 12, 1)},
    );

    expect(find.textContaining('baisse encore, de 2,0 points par jour'), findsOneWidget);
    expect(find.textContaining('hygromètre de matériau'), findsOneWidget);
  });

  testWidgets('une humidité stable dit que le séchage est peut-être fini ou bloqué', (
    pTester,
  ) async {
    await open(pTester, _days((pDay) => 55), pWatched: {'Salon': DateTime(2026, 12, 1)});

    expect(find.textContaining('peut-être fini, ou bloqué'), findsOneWidget);
  });

  testWidgets('une humidité qui remonte invite à aérer', (pTester) async {
    await open(
      pTester,
      _days((pDay) => 40 + 2.0 * pDay),
      pWatched: {'Salon': DateTime(2026, 12, 1)},
    );

    expect(find.textContaining('remonte de 2,0 points par jour'), findsOneWidget);
  });

  testWidgets('arrêter le suivi le retire du fichier', (pTester) async {
    await open(pTester, const [], pWatched: {'Salon': DateTime(2026, 12, 1)});

    await pTester.tap(find.byKey(const Key('drying-stop')));
    await pTester.pumpAndSettle();

    expect(vStore.saved, isEmpty);
    expect(find.byKey(const Key('drying-off')), findsOneWidget);
  });
}
