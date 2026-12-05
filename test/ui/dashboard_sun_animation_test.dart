import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/moon_phase.dart';
import 'package:home/logic/house.dart';
import 'package:home/logic/outdoor_now.dart';
import 'package:home/logic/sun_times.dart';
import 'package:home/ui/dashboard_sun_card.dart';

import '../support/localized.dart';

void main() {
  const vParis = HouseLocation(label: 'Paris', latitude: 48.85, longitude: 2.35);

  Widget card(DateTime pNow, {bool reduceMotion = false, OutdoorNow? pConditions}) => localized(
    MediaQuery(
      data: MediaQueryData(disableAnimations: reduceMotion),
      child: Scaffold(
        body: DashboardSunCard(location: vParis, clock: () => pNow, conditions: pConditions),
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

  for (final (vName, vConditions) in [
    ('pluie', const OutdoorNow(sky: SkyKind.rain, isDay: true, temp: 8, humidity: 90, rainMm: 2)),
    ('neige et gel', const OutdoorNow(sky: SkyKind.snow, isDay: true, temp: -2, humidity: 90)),
    (
      'orage et vent',
      const OutdoorNow(sky: SkyKind.thunder, isDay: true, temp: 18, humidity: 80, windKmh: 50),
    ),
    ('brouillard', const OutdoorNow(sky: SkyKind.fog, isDay: true, temp: 6, humidity: 99)),
    ('ciel couvert', const OutdoorNow(sky: SkyKind.cloudy, isDay: true, temp: 12, humidity: 70)),
  ]) {
    for (final (vWhen, vNow) in [
      ('le jour', DateTime(2026, 11, 29, 12)),
      ('la nuit', DateTime(2026, 11, 29, 23)),
    ]) {
      testWidgets('$vName $vWhen : le ciel se dessine sur tout le tour', (pTester) async {
        await pTester.pumpWidget(card(vNow, pConditions: vConditions));

        // Dont les deux instants d'éclair de l'orage
        for (final vSeconds in [0, 5, 7, 16, 23, 30, 39]) {
          await pTester.pump(Duration(seconds: vSeconds == 0 ? 0 : 1) * vSeconds);
          expect(pTester.takeException(), isNull);
        }
        await pTester.pumpWidget(const SizedBox());
      });
    }
  }

  group('aube et crépuscule', () {
    final vTimes = SunTimes(sunrise: DateTime(2026, 11, 29, 8), sunset: DateTime(2026, 11, 29, 17));

    test('rien en plein jour ni en pleine nuit', () {
      expect(twilightOf(vTimes, DateTime(2026, 11, 29, 12)), 0);
      expect(twilightOf(vTimes, DateTime(2026, 11, 29, 2)), 0);
      expect(twilightOf(vTimes, DateTime(2026, 11, 29, 23)), 0);
    });

    test('au plus fort au lever et au coucher, puis il décroît sur quarante minutes', () {
      expect(twilightOf(vTimes, DateTime(2026, 11, 29, 8)), 1);
      expect(twilightOf(vTimes, DateTime(2026, 11, 29, 7, 40)), closeTo(0.5, 0.01));
      expect(twilightOf(vTimes, DateTime(2026, 11, 29, 6, 59)), 0);
      expect(twilightOf(vTimes, DateTime(2026, 11, 29, 17, 20)), closeTo(0.5, 0.01));
    });
  });

  for (final vNow in [
    DateTime(2026, 11, 29, 7, 50),
    DateTime(2026, 11, 29, 17, 40),
    DateTime(2026, 11, 29, 8, 20),
  ]) {
    testWidgets('au ciel de ${vNow.hour} h ${vNow.minute}, la lueur de l\'horizon se dessine', (
      pTester,
    ) async {
      await pTester.pumpWidget(card(vNow));
      await pTester.pump();

      expect(pTester.takeException(), isNull);
      expect(find.byKey(const Key('dash-sun-sky')), findsOneWidget);
      await pTester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('la prochaine pleine lune est écrite, sauf le soir de la pleine lune', (
    pTester,
  ) async {
    await pTester.pumpWidget(card(DateTime(2026, 1, 18, 23)));
    await pTester.pump();

    expect(find.byKey(const Key('dash-moon-next')), findsOneWidget);
    expect(find.textContaining('Prochaine pleine lune'), findsOneWidget);

    // La carte garde l'heure de sa première construction : on la reconstruit
    await pTester.pumpWidget(const SizedBox());
    // Le modèle de la lune est la lunaison moyenne : le soir de pleine lune est celui qu'il date
    await pTester.pumpWidget(card(nextFullMoon(DateTime(2026, 1, 1, 12))));
    await pTester.pump();

    expect(find.byKey(const Key('dash-moon-next')), findsNothing);
    await pTester.pumpWidget(const SizedBox());
  });

  testWidgets('la lune du soir donne sa phase et la part éclairée', (pTester) async {
    await pTester.pumpWidget(card(DateTime(2026, 1, 3, 23)));
    await pTester.pump();

    expect(find.byKey(const Key('dash-moon')), findsOneWidget);
    expect(find.textContaining('pleine lune'), findsOneWidget);
    expect(find.textContaining('% éclairée'), findsOneWidget);
    await pTester.pumpWidget(const SizedBox());
  });

  testWidgets('avec « réduire les animations », le ciel reste fixe', (pTester) async {
    await pTester.pumpWidget(card(DateTime(2026, 11, 29, 12), reduceMotion: true));
    await pTester.pump(const Duration(seconds: 1));

    expect(pTester.binding.hasScheduledFrame, isFalse);
    expect(find.byKey(const Key('dash-sun-sky')), findsOneWidget);
  });
}
