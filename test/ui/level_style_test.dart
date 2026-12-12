import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/house_health.dart';
import 'package:home/ui/level_style.dart';
import 'package:home/ui/theme.dart';

import '../support/localized.dart';

void main() {
  testWidgets('chaque état a sa propre icône et sa couleur du thème', (pTester) async {
    late BuildContext vContext;
    await pTester.pumpWidget(
      localized(
        Builder(
          builder: (pContext) {
            vContext = pContext;

            return const SizedBox();
          },
        ),
      ),
    );

    final vColors = HomeColors.of(vContext);
    final vOk = levelStyle(vContext, StateLevel.ok);
    final vWatch = levelStyle(vContext, StateLevel.watch);
    final vAlert = levelStyle(vContext, StateLevel.alert);
    final vOff = levelStyle(vContext, StateLevel.off);

    expect({vOk.icon, vWatch.icon, vAlert.icon, vOff.icon}.length, 4);
    expect(vOk.color, vColors.good);
    expect(vWatch.color, vColors.warning);
    expect(vAlert.color, Theme.of(vContext).colorScheme.error);
    expect(vOff.color, Theme.of(vContext).disabledColor);
  });

  test('un résumé de santé se range dans la même table', () {
    expect(levelOfHealth(HealthLevel.ok), StateLevel.ok);
    expect(levelOfHealth(HealthLevel.warn), StateLevel.watch);
    expect(levelOfHealth(HealthLevel.bad), StateLevel.alert);
  });
}
