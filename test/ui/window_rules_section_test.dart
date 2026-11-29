import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/window_rules.dart';
import 'package:home/state/window_rules_controller.dart';
import 'package:home/storage/window_rules_store.dart';
import 'package:home/ui/window_rules_section.dart';

import '../support/localized.dart';

void main() {
  tearDown(() => activeWindowRules = const WindowRules());

  testWidgets('les curseurs règlent les seuils et le bouton les remet', (pTester) async {
    pTester.view.physicalSize = const Size(1080, 2600);
    pTester.view.devicePixelRatio = 3;
    addTearDown(pTester.view.reset);
    final vController = WindowRulesController(MemoryWindowRulesStore());
    await vController.load();
    await pTester.pumpWidget(
      localized(
        Scaffold(
          body: SingleChildScrollView(child: WindowRulesSection(controller: vController)),
        ),
      ),
    );

    expect(find.text('1,5 °C'), findsWidgets);

    await pTester.drag(
      find.descendant(of: find.byKey(const Key('window-min')), matching: find.byType(Slider)),
      const Offset(300, 0),
    );
    await pTester.pumpAndSettle();
    expect(vController.rules.minMinutes, greaterThan(30));

    await pTester.tap(find.byKey(const Key('window-reset')));
    await pTester.pumpAndSettle();
    expect(vController.rules, const WindowRules());
  });
}
