import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/home_indicators.dart';
import 'package:home/logic/sensor_list.dart';
import 'package:home/state/list_prefs_controller.dart';
import 'package:home/storage/list_prefs_store.dart';
import 'package:home/ui/home_indicators_strip.dart';
import 'package:home/ui/list_options_sheet.dart';

import '../support/localized.dart';

void main() {
  testWidgets(
    'le bandeau montre chaque valeur avec son capteur, ou dit qu\'il n\'a pas de mesure',
    (pTester) async {
      await pTester.pumpWidget(
        localized(
          const Scaffold(
            body: HomeIndicatorsStrip(
              values: [
                IndicatorValue(kind: HomeIndicator.mostHumid, value: 62.4),
                IndicatorValue(kind: HomeIndicator.silent, value: 2),
                IndicatorValue(kind: HomeIndicator.average),
              ],
            ),
          ),
        ),
      );

      expect(find.text('62 %'), findsOneWidget);
      expect(find.text('2'), findsOneWidget);
      expect(find.text('pas de mesure récente'), findsOneWidget);
      expect(find.text('Pièce la plus humide'), findsOneWidget);
    },
  );

  group('choix dans la feuille des options', () {
    late ListPrefsController vController;

    Future<void> open(WidgetTester pTester) async {
      vController = ListPrefsController(MemoryListPrefsStore());
      await vController.load();
      pTester.view.physicalSize = const Size(1200, 3000);
      pTester.view.devicePixelRatio = 1;
      addTearDown(pTester.view.reset);
      await pTester.pumpWidget(
        localized(Scaffold(body: ListOptionsSheet(controller: vController))),
      );
    }

    testWidgets('toucher une puce ajoute l\'indicateur, la retoucher le retire', (pTester) async {
      await open(pTester);

      await pTester.tap(find.byKey(const Key('indicator-choice-coldest')));
      await pTester.pumpAndSettle();
      expect(vController.prefs.indicators, [HomeIndicator.coldest]);

      await pTester.tap(find.byKey(const Key('indicator-choice-coldest')));
      await pTester.pumpAndSettle();
      expect(vController.prefs.indicators, isEmpty);
    });

    testWidgets('un cinquième indicateur est refusé avec un message', (pTester) async {
      await open(pTester);
      for (final vKind in HomeIndicator.values.take(maxIndicators)) {
        await vController.toggleIndicator(vKind);
      }
      await pTester.pumpAndSettle();

      await pTester.tap(find.byKey(const Key('indicator-choice-silent')));
      await pTester.pumpAndSettle();

      expect(vController.prefs.indicators, hasLength(maxIndicators));
      expect(vController.prefs.indicators, isNot(contains(HomeIndicator.silent)));
      expect(find.textContaining('Quatre indicateurs au plus'), findsOneWidget);
    });

    testWidgets('remettre l\'affichage de départ garde les indicateurs', (pTester) async {
      await open(pTester);
      await vController.toggleIndicator(HomeIndicator.average);
      await vController.setSort(ListSort.name);
      await pTester.pumpAndSettle();

      await pTester.tap(find.byKey(const Key('list-reset')));
      await pTester.pumpAndSettle();

      expect(vController.prefs.indicators, [HomeIndicator.average]);
    });
  });
}
