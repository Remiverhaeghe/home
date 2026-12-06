import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/ui/dashboard_sun_card.dart';
import 'package:home/app.dart';
import 'package:home/logic/dashboard_prefs.dart';
import 'package:home/logic/house.dart';
import 'package:home/logic/reading.dart';
import 'package:home/state/dashboard_prefs_controller.dart';
import 'package:home/state/house_controller.dart';
import 'package:home/state/sensors_controller.dart';
import 'package:home/storage/dashboard_prefs_store.dart';
import 'package:home/storage/house_store.dart';
import 'package:home/storage/sensor_store.dart';

void main() {
  skyTests();

  Future<DashboardPrefsController> open(
    WidgetTester pTester, {
    HouseLocation? pLocation,
    DateTime? pNow,
  }) async {
    final vSensors = SensorsController(MemorySensorStore());
    await vSensors.load();
    final vHouse = HouseController(MemoryHouseStore(House(location: pLocation)));
    await vHouse.load();
    final vPrefs = DashboardPrefsController(MemoryDashboardPrefsStore());
    await vPrefs.load();
    await pTester.pumpWidget(
      HomeApp(
        controller: vSensors,
        houseController: vHouse,
        dashboardPrefs: vPrefs,
        clock: () => pNow ?? DateTime(2026, 11, 29, 12),
      ),
    );
    await pTester.pumpAndSettle();

    return vPrefs;
  }

  const vParis = HouseLocation(label: 'Paris', latitude: 48.85, longitude: 2.35);

  testWidgets('la tendance de la semaine est montrée avec l\'écart', (pTester) async {
    pTester.view.physicalSize = const Size(1080, 6000);
    pTester.view.devicePixelRatio = 3;
    addTearDown(pTester.view.reset);
    final vNow = DateTime(2026, 11, 29, 12);
    final vSensors = SensorsController(
      MemorySensorStore([
        Sensor(
          name: 'Salon',
          readings: [
            Reading(at: vNow.subtract(const Duration(days: 9)), temp: 18, humidity: 50),
            Reading(at: vNow.subtract(const Duration(days: 2)), temp: 21, humidity: 50),
          ],
        ),
      ]),
    );
    await vSensors.load();
    await pTester.pumpWidget(HomeApp(controller: vSensors, clock: () => vNow));
    await pTester.pumpAndSettle();

    expect(find.byKey(const Key('dash-trend')), findsOneWidget);
    expect(find.textContaining('Cette semaine : 21'), findsOneWidget);
    expect(find.textContaining('+3'), findsWidgets);
  });

  testWidgets('le fond de l\'accueil se teinte quand la maison est fraîche, pas au confort', (
    pTester,
  ) async {
    pTester.view.physicalSize = const Size(1080, 6000);
    pTester.view.devicePixelRatio = 3;
    addTearDown(pTester.view.reset);
    final vNow = DateTime(2026, 11, 29, 12);

    Future<Color> backgroundFor(double pTemp) async {
      final vSensors = SensorsController(
        MemorySensorStore([
          Sensor(
            name: 'a',
            readings: [Reading(at: vNow, temp: pTemp, humidity: 50)],
          ),
        ]),
      );
      await vSensors.load();
      final vHouse = HouseController(
        MemoryHouseStore(const House(places: {'a': SensorPlace(room: 'Salon', floor: 0)})),
      );
      await vHouse.load();
      await pTester.pumpWidget(
        HomeApp(controller: vSensors, houseController: vHouse, clock: () => vNow),
      );
      await pTester.pumpAndSettle();

      return pTester.widget<ColoredBox>(find.byKey(const Key('dash-background'))).color;
    }

    final vCold = await backgroundFor(16);
    final vComfort = await backgroundFor(21);

    expect(vCold, isNot(vComfort));
    expect(vCold.b, greaterThan(vCold.r));
  });

  testWidgets('le soleil et le saint du jour sont montrés', (pTester) async {
    pTester.view.physicalSize = const Size(1080, 6000);
    pTester.view.devicePixelRatio = 3;
    addTearDown(pTester.view.reset);
    await open(pTester, pLocation: vParis);

    expect(find.byKey(const Key('dash-sun-sky')), findsOneWidget);
    expect(find.byKey(const Key('dash-rise')), findsOneWidget);
    expect(find.byKey(const Key('dash-set')), findsOneWidget);
    expect(find.text('Saturnin'), findsOneWidget);
  });

  testWidgets('le bloc soleil montre un soleil le jour', (pTester) async {
    pTester.view.physicalSize = const Size(1080, 6000);
    pTester.view.devicePixelRatio = 3;
    addTearDown(pTester.view.reset);
    await open(pTester, pLocation: vParis);

    expect(pTester.widget<Icon>(find.byKey(const Key('dash-sun-icon'))).icon, Icons.wb_sunny);
  });

  testWidgets('le bloc soleil montre une lune la nuit', (pTester) async {
    pTester.view.physicalSize = const Size(1080, 6000);
    pTester.view.devicePixelRatio = 3;
    addTearDown(pTester.view.reset);
    await open(pTester, pLocation: vParis, pNow: DateTime(2026, 11, 29, 23));

    expect(
      pTester.widget<Icon>(find.byKey(const Key('dash-sun-icon'))).icon,
      Icons.nightlight_round,
    );
  });

  testWidgets('sans position de la maison, le soleil le dit', (pTester) async {
    pTester.view.physicalSize = const Size(1080, 6000);
    pTester.view.devicePixelRatio = 3;
    addTearDown(pTester.view.reset);
    await open(pTester);

    expect(find.byKey(const Key('dash-sun-nolocation')), findsOneWidget);
    expect(find.byKey(const Key('dash-sun-sky')), findsNothing);
  });

  testWidgets('un jour de fête, la fête s\'ajoute au saint', (pTester) async {
    pTester.view.physicalSize = const Size(1080, 6000);
    pTester.view.devicePixelRatio = 3;
    addTearDown(pTester.view.reset);
    await open(pTester, pNow: DateTime(2026, 4, 5, 12));

    expect(find.byKey(const Key('dash-feast-Pâques')), findsOneWidget);
  });

  testWidgets('l\'accueil réunit saint, météo et soleil dans la carte Aujourd\'hui', (
    pTester,
  ) async {
    pTester.view.physicalSize = const Size(1080, 6000);
    pTester.view.devicePixelRatio = 3;
    addTearDown(pTester.view.reset);
    await open(pTester, pLocation: vParis);

    final vToday = find.byKey(const Key('dash-today'));
    expect(vToday, findsOneWidget);
    for (final vKey in ['dash-saint', 'dash-outside', 'dash-sun']) {
      expect(find.descendant(of: vToday, matching: find.byKey(Key(vKey))), findsOneWidget);
    }
  });

  testWidgets('la loupe de l\'accueil ouvre la recherche', (pTester) async {
    await open(pTester, pLocation: vParis);

    await pTester.tap(find.byKey(const Key('dash-search')));
    await pTester.pumpAndSettle();

    expect(find.byKey(const Key('search-field')), findsOneWidget);
  });

  testWidgets('cacher un bloc le retire, tout cacher le dit', (pTester) async {
    pTester.view.physicalSize = const Size(1080, 6000);
    pTester.view.devicePixelRatio = 3;
    addTearDown(pTester.view.reset);
    final vPrefs = await open(pTester, pLocation: vParis);

    await pTester.tap(find.byKey(const Key('dash-options')));
    await pTester.pumpAndSettle();
    expect(find.byKey(const Key('dash-today')), findsOneWidget);
    await pTester.tap(find.byKey(const Key('dash-option-today')));
    await pTester.pumpAndSettle();
    expect(find.byKey(const Key('dash-today')), findsNothing);
    expect(find.byKey(const Key('dash-saint')), findsNothing);

    for (final vBlock in defaultDashBlocks.where((pBlock) => pBlock != DashBlock.today)) {
      await pTester.tap(find.byKey(Key('dash-option-${vBlock.name}')));
      await pTester.pumpAndSettle();
    }
    expect(vPrefs.prefs.shown, isEmpty);
    await pTester.tapAt(const Offset(5, 5));
    await pTester.pumpAndSettle();
    expect(find.byKey(const Key('dash-nothing')), findsOneWidget);
  });

  testWidgets('les flèches changent l\'ordre des blocs', (pTester) async {
    pTester.view.physicalSize = const Size(1080, 6000);
    pTester.view.devicePixelRatio = 3;
    addTearDown(pTester.view.reset);
    final vPrefs = await open(pTester, pLocation: vParis);

    await pTester.tap(find.byKey(const Key('dash-options')));
    await pTester.pumpAndSettle();
    await pTester.tap(find.byKey(const Key('dash-down-status')));
    await pTester.pumpAndSettle();

    expect(vPrefs.prefs.shown.first.name, 'quick');
    await pTester.tap(find.byKey(const Key('dash-reset')));
    await pTester.pumpAndSettle();
    expect(vPrefs.prefs.shown.first.name, 'status');
  });

  testWidgets('l\'écran de démarrage se choisit dans le réglage de l\'accueil', (pTester) async {
    pTester.view.physicalSize = const Size(1080, 3200);
    pTester.view.devicePixelRatio = 3;
    addTearDown(pTester.view.reset);
    final vPrefs = await open(pTester, pLocation: vParis);

    await pTester.tap(find.byKey(const Key('dash-options')));
    await pTester.pumpAndSettle();
    await pTester.ensureVisible(find.byKey(const Key('dash-start-sensors')));
    await pTester.tap(find.byKey(const Key('dash-start-sensors')));
    await pTester.pumpAndSettle();

    expect(vPrefs.prefs.start, StartScreen.sensors);
  });
}

void skyTests() {
  test('le ciel est bleu à midi, orangé près du lever et du coucher, bleu nuit la nuit', () {
    final vNight = skyColors(null);
    final vNoon = skyColors(0.5);
    final vDawn = skyColors(0.125);
    final vDusk = skyColors(0.875);

    expect(vNight.$1, const Color(0xFF0B1B3A));
    expect(vNoon.$1, const Color(0xFF4FA3E0));
    expect(vDawn.$1, isNot(vNoon.$1));
    expect(vDawn.$1, vDusk.$1);
    expect(skyColors(0.25).$1, vNoon.$1);
  });
}
