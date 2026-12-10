import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/ui/debounced_setpoint.dart';

void main() {
  testWidgets('quitter l\'écran juste après un appui envoie quand même la consigne', (
    pTester,
  ) async {
    final vSent = <double>[];
    await pTester.pumpWidget(
      MaterialApp(
        home: DebouncedSetpoint(
          value: 20,
          step: 0.5,
          delay: const Duration(seconds: 5),
          onSend: vSent.add,
          builder: (pContext, pShown, pLower, pRaise) =>
              TextButton(onPressed: pRaise, child: Text('$pShown')),
        ),
      ),
    );

    await pTester.tap(find.text('20.0'));
    await pTester.pump();
    expect(vSent, isEmpty);

    await pTester.pumpWidget(const MaterialApp(home: SizedBox()));

    expect(vSent, [20.5]);
  });
}
