@Tags(['captures'])
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/app.dart';
import 'package:home/logic/house.dart';
import 'package:home/logic/outdoor_now.dart';
import 'package:home/logic/reading.dart';
import 'package:home/state/weather_controller.dart';
import 'package:home/storage/weather_store.dart';
import 'package:home/state/house_controller.dart';
import 'package:home/state/house_plan_controller.dart';
import 'package:home/state/sensors_controller.dart';
import 'package:home/storage/house_plan_store.dart';
import 'package:home/storage/house_store.dart';
import 'package:home/storage/sensor_store.dart';

import '../support/fake_weather.dart';
import '../support/menu.dart';
import 'demo.dart';

/// Polices de Flutter : sans elles, les tests dessinent des carrés à la place du texte.
Future<void> loadCaptureFonts() async {
  final vRoot = Platform.environment['FLUTTER_ROOT'];
  if (vRoot == null) {
    fail('FLUTTER_ROOT doit pointer vers le SDK Flutter pour charger les polices');
  }
  final vFiles = Directory(
    '$vRoot/bin/cache/artifacts/material_fonts',
  ).listSync().whereType<File>().toList();
  ByteData vRead(File pFile) => ByteData.sublistView(pFile.readAsBytesSync());
  bool vNamed(File pFile, String pStart) =>
      pFile.uri.pathSegments.last.toLowerCase().startsWith(pStart);

  // Roboto sert aussi de police par défaut des tests (« FlutterTest ») : un style sans famille,
  // comme le titre de la barre d'application, s'écrit alors en lettres et non en carrés.
  for (final vFamily in ['Roboto', 'FlutterTest']) {
    final vRoboto = FontLoader(vFamily);
    for (final vFile in vFiles.where((pFile) => vNamed(pFile, 'roboto-'))) {
      vRoboto.addFont(Future.value(vRead(vFile)));
    }
    await vRoboto.load();
  }
  final vIcons = FontLoader('MaterialIcons')
    ..addFont(
      Future.value(vRead(vFiles.firstWhere((pFile) => vNamed(pFile, 'materialicons-regular')))),
    );
  await vIcons.load();
}

Future<void> captureScreen(String pName) =>
    expectLater(find.byType(MaterialApp), matchesGoldenFile('png/$pName.png'));

void _done() => debugDisableShadows = true;

/// [pList] ouvre la liste des capteurs, derrière la tuile « Capteurs » de l'onglet Appareils.
const _demoPlace = HouseLocation(label: 'Maison', latitude: 50.63, longitude: 3.06);

Future<void> openCaptureApp(
  WidgetTester pTester, {
  int pTab = 1,
  DateTime? pNow,
  bool pList = false,
  bool pWeather = false,
}) async {
  // Écran de téléphone : 1080 × 2340 pixels
  pTester.view.physicalSize = const Size(1080, 2340);
  pTester.view.devicePixelRatio = 3;
  addTearDown(pTester.view.reset);
  // Les tests remplacent les ombres par un trait ; les captures veulent les vraies. Remises en
  // fin de test par _done, avant le contrôle des variables de dessin.
  debugDisableShadows = false;

  final vSensors = SensorsController(MemorySensorStore(demoSensors()));
  await vSensors.load();
  // Accueil : une maison fictive située (Lille) et une météo fictive, pour montrer le soleil, la
  // lune et le temps dehors plutôt que les invitations à les régler
  final vHouse = HouseController(
    MemoryHouseStore(pWeather ? demoHouse().withLocation(_demoPlace) : demoHouse()),
  );
  await vHouse.load();
  WeatherController? vWeather;
  if (pWeather) {
    final vAt = pNow ?? DateTime.now();
    final vLink =
        FakeWeatherLink([
            for (var vHour = 48; vHour >= 0; vHour--)
              Reading(
                at: vAt.subtract(Duration(hours: vHour)),
                temp: 6 - (vHour % 24 - 12).abs() / 4,
                humidity: 82,
              ),
          ])
          ..conditionsNow = const OutdoorNow(
            sky: SkyKind.partly,
            isDay: false,
            temp: 4.5,
            humidity: 84,
            apparent: 2,
            windKmh: 12,
            tempMin: 2,
            tempMax: 9,
          );
    vWeather = WeatherController(MemoryWeatherStore(), vLink, clock: () => vAt);
    await vWeather.setEnabled(pEnabled: true);
    await vWeather.refresh(_demoPlace);
  }
  final vPlan = HousePlanController(MemoryHousePlanStore());
  await vPlan.load(seed: vHouse.house);
  await pTester.pumpWidget(
    HomeApp(
      startTab: pTab,
      controller: vSensors,
      houseController: vHouse,
      housePlan: vPlan,
      weatherController: vWeather,
      clock: pNow == null ? DateTime.now : () => pNow,
    ),
  );
  await pTester.pumpAndSettle();
  if (pList) {
    await pTester.tap(find.byKey(const Key('devices-sensors')));
    await pTester.pumpAndSettle();
  }
}

void main() {
  setUpAll(() async {
    // Pas de bandeau « DEBUG » sur des images faites pour le README et le portfolio
    WidgetsApp.debugAllowBannerOverride = false;
    await loadCaptureFonts();
  });

  testWidgets('capteurs de la maison', (pTester) async {
    await openCaptureApp(pTester, pList: true);

    await captureScreen('01-capteurs');
    _done();
  });

  testWidgets('courbes d\'un capteur', (pTester) async {
    await openCaptureApp(pTester, pList: true);

    await pTester.tap(find.text('Salon'));
    await pTester.pumpAndSettle();

    await captureScreen('02-capteur');
    _done();
  });

  testWidgets('les pièces', (pTester) async {
    await openCaptureApp(pTester);

    await openMenuEntry(pTester, 'Les pièces');
    await pTester.pumpAndSettle();

    await captureScreen('03-pieces');
    _done();
  });

  testWidgets('tendances d\'un capteur', (pTester) async {
    await openCaptureApp(pTester, pList: true);

    await pTester.tap(find.text('Salon'));
    await pTester.pumpAndSettle();
    await pTester.scrollUntilVisible(find.text('Plus d\'analyses'), 300);
    // Les textes plus courts laissent le bouton au ras de l'écran : on le ramène bien dedans
    await pTester.ensureVisible(find.text('Plus d\'analyses'));
    await pTester.pumpAndSettle();
    await pTester.tap(find.text('Plus d\'analyses'));
    await pTester.pumpAndSettle();
    await pTester.ensureVisible(find.text('Tendances'));
    await pTester.pumpAndSettle();

    await captureScreen('04-tendances');
    _done();
  });

  testWidgets('recherche', (pTester) async {
    await openCaptureApp(pTester);

    await pTester.tap(find.byTooltip('Rechercher'));
    await pTester.pumpAndSettle();
    await pTester.enterText(find.byKey(const Key('search-field')), 'ch');
    await pTester.pumpAndSettle();

    await captureScreen('05-recherche');
    _done();
  });

  testWidgets('visite guidée', (pTester) async {
    await openCaptureApp(pTester);

    await openMenuEntry(pTester, 'Visite guidée');

    await captureScreen('06-visite');
    _done();
  });

  testWidgets('entretien des capteurs', (pTester) async {
    await openCaptureApp(pTester);

    await openMenuEntry(pTester, 'Entretien des capteurs');

    await captureScreen('07-entretien');
    _done();
  });

  testWidgets('accueil de la maison', (pTester) async {
    // Juste après le dernier relevé de démonstration (28 novembre, 22 h) : aucun capteur muet
    await openCaptureApp(pTester, pTab: 0, pNow: DateTime(2026, 11, 28, 22, 20), pWeather: true);

    await captureScreen('08-accueil');
    _done();
  });

  testWidgets('pourquoi il fait froid dans une pièce', (pTester) async {
    await openCaptureApp(pTester, pNow: DateTime(2026, 11, 28, 22, 30), pList: true);

    await pTester.tap(find.text('Cellier'));
    await pTester.pumpAndSettle();
    await pTester.scrollUntilVisible(find.text('Plus d\'analyses'), 300);
    // Les textes plus courts laissent le bouton au ras de l'écran : on le ramène bien dedans
    await pTester.ensureVisible(find.text('Plus d\'analyses'));
    await pTester.pumpAndSettle();
    await pTester.tap(find.text('Plus d\'analyses'));
    await pTester.pumpAndSettle();
    await pTester.ensureVisible(find.text('Pourquoi il fait froid ici ?'));
    await pTester.pumpAndSettle();

    await captureScreen('09-pourquoi-froid');
    _done();
  });

  testWidgets('plan de la maison', (pTester) async {
    await openCaptureApp(pTester);

    await openMenuEntry(pTester, 'Plan de la maison');

    await captureScreen('10-plan');
    _done();
  });

  testWidgets('plan de la maison en isométrique', (pTester) async {
    await openCaptureApp(pTester);

    await openMenuEntry(pTester, 'Plan de la maison');
    await pTester.tap(find.byKey(const Key('plan-iso-toggle')));
    await pTester.pumpAndSettle();

    await captureScreen('11-plan-iso');
    _done();
  });
}
