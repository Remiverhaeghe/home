import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/app.dart';
import 'package:home/logic/dashboard_prefs.dart';
import 'package:home/logic/pellet.dart';
import 'package:home/logic/reading.dart';
import 'package:home/state/dashboard_prefs_controller.dart';
import 'package:home/state/house_controller.dart';
import 'package:home/state/pellet_controller.dart';
import 'package:home/state/sensors_controller.dart';
import 'package:home/state/weather_controller.dart';
import 'package:home/storage/dashboard_prefs_store.dart';
import 'package:home/storage/error_log_store.dart';
import 'package:home/storage/house_store.dart';
import 'package:home/storage/pellet_store.dart';
import 'package:home/storage/sensor_store.dart';
import 'package:home/storage/weather_store.dart';

import '../support/fake_pellet.dart';
import '../support/fake_weather.dart';

const _stove = PelletStove(name: 'Poêle', host: '192.168.1.60', serial: 'S', password: 'P');

void main() {
  Future<SensorsController> sensors() async {
    final vController = SensorsController(MemorySensorStore());
    await vController.load();

    return vController;
  }

  Future<void> open(
    WidgetTester pTester, {
    WeatherController? pWeather,
    int pStart = 0,
    bool pWithLog = false,
  }) async {
    // Écran haut : l'accueil est une liste, ses blocs du bas ne sont construits que s'ils sont visibles
    pTester.view.physicalSize = const Size(1080, 3200);
    pTester.view.devicePixelRatio = 3;
    addTearDown(pTester.view.reset);
    final vSensors = await sensors();
    await pTester.pumpWidget(
      HomeApp(
        controller: vSensors,
        weatherController: pWeather,
        errorLog: pWithLog ? MemoryErrorLogStore() : null,
        startTab: pStart,
      ),
    );
    await pTester.pumpAndSettle();
  }

  testWidgets('l\'appli s\'ouvre sur l\'accueil, sans capteur ni météo', (pTester) async {
    await open(pTester);

    expect(find.byKey(const Key('dash-outside')), findsOneWidget);
    expect(find.byKey(const Key('dash-empty')), findsOneWidget);
    expect(find.textContaining('La météo extérieure est coupée'), findsOneWidget);
  });

  testWidgets('la météo du moment s\'affiche dehors quand elle est activée', (pTester) async {
    final vWeather = WeatherController(
      MemoryWeatherStore(
        enabled: true,
        readings: [Reading(at: DateTime(2026, 11, 29, 21), temp: 7.5, humidity: 81)],
      ),
      FakeWeatherLink(),
    );
    await vWeather.load();

    await open(pTester, pWeather: vWeather);

    expect(find.textContaining('81 %'), findsOneWidget);
  });

  testWidgets('les onglets mènent aux capteurs, aux réglages, et le bouton aux capteurs', (
    pTester,
  ) async {
    await open(pTester, pWithLog: true);

    await pTester.tap(find.byKey(const Key('tab-sensors')));
    await pTester.pumpAndSettle();
    expect(find.byTooltip('Rechercher'), findsOneWidget);

    await pTester.tap(find.byKey(const Key('tab-menu')));
    await pTester.pumpAndSettle();
    await pTester.tap(find.byKey(const Key('menu-Réglages')));
    await pTester.pumpAndSettle();
    expect(find.byKey(const Key('settings-about')), findsOneWidget);

    pTester.state<NavigatorState>(find.byType(Navigator).first).pop();
    await pTester.pumpAndSettle();
    await pTester.tap(find.byKey(const Key('tab-home')));
    await pTester.pumpAndSettle();
    await pTester.scrollUntilVisible(
      find.byKey(const Key('dash-sensors')),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await pTester.tap(find.byKey(const Key('dash-sensors')));
    await pTester.pumpAndSettle();
    expect(find.byTooltip('Rechercher'), findsOneWidget);
  });

  testWidgets('À propos s\'ouvre depuis les réglages', (pTester) async {
    await open(pTester, pStart: 3, pWithLog: true);
    await pTester.tap(find.byKey(const Key('menu-Réglages')));
    await pTester.pumpAndSettle();

    await pTester.tap(find.byKey(const Key('settings-about')));
    await pTester.pumpAndSettle();

    expect(find.text('À propos de Home'), findsOneWidget);
  });

  testWidgets('sans rien à régler, les réglages le disent', (pTester) async {
    await open(pTester, pStart: 3);
    await pTester.tap(find.byKey(const Key('menu-Réglages')));
    await pTester.pumpAndSettle();

    expect(find.byKey(const Key('settings-empty')), findsOneWidget);
  });

  testWidgets('sans maison, la barre n\'a que trois onglets', (pTester) async {
    await open(pTester);

    expect(find.byKey(const Key('tab-rooms')), findsNothing);
    expect(find.byKey(const Key('tab-heating')), findsNothing);
    expect(find.byKey(const Key('tab-sensors')), findsOneWidget);
  });

  testWidgets('un onglet absent au démarrage ramène à l\'accueil', (pTester) async {
    await open(pTester, pStart: 2);

    expect(find.byKey(const Key('dash-outside')), findsOneWidget);
  });

  testWidgets('avec une maison et un poêle, Maison apparaît et Appareils porte le poêle', (
    pTester,
  ) async {
    pTester.view.physicalSize = const Size(1080, 3200);
    pTester.view.devicePixelRatio = 3;
    addTearDown(pTester.view.reset);
    final vSensors = await sensors();
    final vHouse = HouseController(MemoryHouseStore());
    await vHouse.load();
    final vPellet = PelletController(MemoryPelletStore(_stove), FakePelletLink());
    await vPellet.load();
    await pTester.pumpWidget(
      HomeApp(controller: vSensors, houseController: vHouse, pelletController: vPellet),
    );
    await pTester.pumpAndSettle();

    expect(find.byKey(const Key('tab-heating')), findsNothing);
    await pTester.tap(find.byKey(const Key('tab-sensors')));
    await pTester.pumpAndSettle();
    expect(find.text('Appareils'), findsWidgets);
    expect(find.byKey(const Key('heating-pellet')), findsOneWidget);
    expect(find.byKey(const Key('heating-ac')), findsNothing);

    await pTester.tap(find.byKey(const Key('tab-rooms')));
    await pTester.pumpAndSettle();
    expect(find.text('Les pièces'), findsWidgets);
  });

  testWidgets('l\'écran de démarrage choisi s\'ouvre au lancement', (pTester) async {
    final vSensors = await sensors();
    final vPrefs = DashboardPrefsController(MemoryDashboardPrefsStore());
    await vPrefs.load();
    await vPrefs.setStart(StartScreen.sensors);
    await pTester.pumpWidget(HomeApp(controller: vSensors, dashboardPrefs: vPrefs));
    await pTester.pumpAndSettle();

    expect(find.byTooltip('Rechercher'), findsOneWidget);
    expect(find.byKey(const Key('dash-outside')), findsNothing);
  });

  testWidgets('le menu range les écrans par famille et la recherche les filtre', (pTester) async {
    await open(pTester, pStart: 3);

    expect(find.text('Analyses et conseils'), findsNothing);
    expect(find.byKey(const Key('menu-Réglages')), findsOneWidget);
    expect(find.byKey(const Key('menu-search')), findsOneWidget);

    await pTester.enterText(find.byKey(const Key('menu-search')), 'zzzz');
    await pTester.pumpAndSettle();
    expect(find.byKey(const Key('menu-none')), findsOneWidget);

    await pTester.enterText(find.byKey(const Key('menu-search')), 'reglages');
    await pTester.pumpAndSettle();
    expect(find.byKey(const Key('menu-Réglages')), findsOneWidget);
  });

  testWidgets('les analyses quittent le menu pour l\'onglet Appareils', (pTester) async {
    final vWeather = WeatherController(MemoryWeatherStore(enabled: true), FakeWeatherLink());
    await vWeather.load();
    await open(pTester, pWeather: vWeather, pStart: 3);

    expect(find.byKey(const Key('menu-Prévisions et conseils')), findsNothing);
    expect(find.byKey(const Key('menu-Réglages')), findsOneWidget);

    await pTester.tap(find.byKey(const Key('tab-sensors')));
    await pTester.pumpAndSettle();

    expect(find.byKey(const Key('menu-tile-Prévisions et conseils')), findsOneWidget);
  });
}
