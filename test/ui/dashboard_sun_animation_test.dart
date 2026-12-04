import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/house.dart';
import 'package:home/ui/dashboard_sun_card.dart';

import '../support/localized.dart';

void main() {
  const vParis = HouseLocation(label: 'Paris', latitude: 48.85, longitude: 2.35);

  Widget card(DateTime pNow, {bool reduceMotion = false}) => localized(
    MediaQuery(
      data: MediaQueryData(disableAnimations: reduceMotion),
      child: Scaffold(
        body: DashboardSunCard(location: vParis, clock: () => pNow),
      ),
    ),
  );

  setUp(() => skyAnimationEnabled = true);
  tearDown(() => skyAnimationEnabled = false);

  for (final (vName, vNow) in [
    ('le jour, des nuages passent', DateTime(2026, 11, 29, 12)),
    ('la nuit, les étoiles scintillent et une étoile file', DateTime(2026, 11, 29, 23)),
  ]) {
    testWidgets(vName, (pTester) async {
      await pTester.pumpWidget(card(vNow));

      // Plusieurs moments du tour, dont ceux où passent les étoiles filantes
      for (final vSeconds in [0, 5, 12, 14, 19, 30, 33, 39]) {
        await pTester.pump(Duration(seconds: vSeconds == 0 ? 0 : 1) * vSeconds);
        expect(pTester.takeException(), isNull);
      }
      expect(pTester.binding.hasScheduledFrame, isTrue);

      // Le tour reprend sans fin ; on retire le widget pour arrêter le ticker
      await pTester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('avec « réduire les animations », le ciel reste fixe', (pTester) async {
    await pTester.pumpWidget(card(DateTime(2026, 11, 29, 12), reduceMotion: true));
    await pTester.pump(const Duration(seconds: 1));

    expect(pTester.binding.hasScheduledFrame, isFalse);
    expect(find.byKey(const Key('dash-sun-arc')), findsOneWidget);
  });
}
