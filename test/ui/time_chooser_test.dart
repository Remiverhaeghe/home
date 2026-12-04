import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/ui/time_chooser.dart';

import '../support/localized.dart';

void main() {
  Future<void> open(WidgetTester pTester, void Function(TimeOfDay?) pOnResult) async {
    pTester.view.physicalSize = const Size(1080, 2000);
    pTester.view.devicePixelRatio = 3;
    addTearDown(pTester.view.reset);
    await pTester.pumpWidget(
      localized(
        Scaffold(
          body: Builder(
            builder: (pContext) => TextButton(
              key: const Key('open'),
              onPressed: () async =>
                  pOnResult(await chooseTimeWheel(pContext, const TimeOfDay(hour: 7, minute: 33))),
              child: const Text('Choisir'),
            ),
          ),
        ),
      ),
    );
    await pTester.tap(find.byKey(const Key('open')));
    await pTester.pumpAndSettle();
  }

  testWidgets('valider rend l\'heure de départ ramenée au pas de cinq minutes', (pTester) async {
    TimeOfDay? vResult;
    await open(pTester, (pTime) => vResult = pTime);

    expect(find.byKey(const Key('time-wheel')), findsOneWidget);

    await pTester.tap(find.byKey(const Key('time-confirm')));
    await pTester.pumpAndSettle();

    expect(vResult, const TimeOfDay(hour: 7, minute: 30));
  });

  testWidgets('annuler ne rend rien', (pTester) async {
    TimeOfDay? vResult = const TimeOfDay(hour: 1, minute: 0);
    await open(pTester, (pTime) => vResult = pTime);

    await pTester.tap(find.text('Annuler'));
    await pTester.pumpAndSettle();

    expect(vResult, isNull);
  });
}
