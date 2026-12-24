import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/sensor_link.dart';
import 'package:home/ui/link_light.dart';

import '../support/localized.dart';

void main() {
  for (final vCase in {
    LinkLevel.good: 'Liaison bonne',
    LinkLevel.shaky: 'Liaison fragile : pile ou distance',
    LinkLevel.lost: 'Ne répond plus : pile ou distance',
    LinkLevel.unknown: 'Liaison inconnue',
  }.entries) {
    testWidgets('le feu ${vCase.key.name} a son mot en info-bulle', (pTester) async {
      await pTester.pumpWidget(localized(Scaffold(body: LinkLight(level: vCase.key))));

      expect(find.byTooltip(vCase.value), findsOneWidget);
    });
  }
}
