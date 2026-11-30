import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/app.dart';
import 'package:home/logic/appearance.dart';
import 'package:home/logic/units.dart';
import 'package:home/state/appearance_controller.dart';
import 'package:home/state/sensors_controller.dart';
import 'package:home/storage/appearance_store.dart';
import 'package:home/storage/sensor_store.dart';
import 'package:home/ui/appearance_screen.dart';
import 'package:home/ui/theme.dart';

import '../support/localized.dart';

void main() {
  testWidgets('les choix de thème et de taille sont rangés', (pTester) async {
    final vStore = MemoryAppearanceStore();
    final vController = AppearanceController(vStore);
    await pTester.pumpWidget(localized(AppearanceScreen(controller: vController)));

    await pTester.tap(find.text('Clair'));
    await pTester.pumpAndSettle();
    await pTester.tap(find.text('Très grande'));
    await pTester.pumpAndSettle();

    expect(vStore.saved.theme, ThemeChoice.light);
    expect(vStore.saved.textScale, 1.3);
  });

  testWidgets('le thème horaire se choisit et explique ses heures', (pTester) async {
    final vStore = MemoryAppearanceStore();
    final vController = AppearanceController(vStore);
    await pTester.pumpWidget(localized(AppearanceScreen(controller: vController)));

    expect(find.byKey(const Key('theme-schedule-hint')), findsNothing);

    await pTester.tap(find.text('Horaire'));
    await pTester.pumpAndSettle();

    expect(vStore.saved.theme, ThemeChoice.schedule);
    expect(find.byKey(const Key('theme-schedule-hint')), findsOneWidget);
    expect(
      find.text(
        'Clair le jour, sombre la nuit : du lever au coucher du soleil à la maison quand son lieu est saisi, sinon de 7 h à 20 h.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('le choix de l\'unité est rangé et change l\'exemple', (pTester) async {
    final vStore = MemoryAppearanceStore();
    final vController = AppearanceController(vStore);
    await pTester.pumpWidget(localized(AppearanceScreen(controller: vController)));

    expect(find.textContaining('21,5 °C, 48 %'), findsOneWidget);

    await pTester.tap(find.text('Degrés Fahrenheit (°F)'));
    await pTester.pumpAndSettle();

    expect(vStore.saved.temperatureUnit, TemperatureUnit.fahrenheit);
    expect(find.textContaining('70,7 °F, 48 %'), findsOneWidget);
  });

  testWidgets('l\'appli passe en anglais quand on le choisit', (pTester) async {
    final vController = AppearanceController(MemoryAppearanceStore());
    await vController.load();
    final vSensors = SensorsController(MemorySensorStore());
    await pTester.pumpWidget(HomeApp(startTab: 1, controller: vSensors, appearance: vController));
    await pTester.pumpAndSettle();

    expect(find.text('Capteurs de la maison'), findsOneWidget);

    await vController.setLanguage(AppLanguage.english);
    await pTester.pumpAndSettle();

    expect(find.text('Home sensors'), findsOneWidget);
  });

  test('le thème clair a une palette plus sombre pour rester lisible', () {
    final vLight = buildTheme(pBrightness: Brightness.light);

    expect(vLight.brightness, Brightness.light);
    expect(vLight.extension<HomeColors>(), HomeColors.paper);
    expect(buildTheme().extension<HomeColors>(), HomeColors.slate);
  });

  testWidgets('l\'appli suit le thème choisi et agrandit le texte', (pTester) async {
    final vController = AppearanceController(
      MemoryAppearanceStore(const AppearanceSettings(theme: ThemeChoice.light, textScale: 1.5)),
    );
    await vController.load();
    final vSensors = SensorsController(MemorySensorStore());

    await pTester.pumpWidget(HomeApp(startTab: 1, controller: vSensors, appearance: vController));
    await pTester.pumpAndSettle();

    final vContext = pTester.element(find.byType(Scaffold).first);
    expect(Theme.of(vContext).brightness, Brightness.light);
    expect(MediaQuery.textScalerOf(vContext).scale(10), 15);
  });

  testWidgets('l\'horloge 12 h et le contraste élevé se règlent et se rangent', (pTester) async {
    final vStore = MemoryAppearanceStore();
    final vController = AppearanceController(vStore);
    pTester.view.physicalSize = const Size(800, 2000);
    pTester.view.devicePixelRatio = 1;
    addTearDown(pTester.view.reset);
    await pTester.pumpWidget(localized(AppearanceScreen(controller: vController)));

    await pTester.tap(find.byKey(const Key('appearance-clock12')));
    await pTester.pumpAndSettle();
    await pTester.tap(find.byKey(const Key('appearance-contrast')));
    await pTester.pumpAndSettle();

    expect(vStore.saved.clock12h, isTrue);
    expect(vStore.saved.highContrast, isTrue);
  });

  test('le thème à contraste élevé pousse le fond et le texte au noir et au blanc', () {
    final vDark = buildTheme(pContrast: true);
    final vLight = buildTheme(pBrightness: Brightness.light, pContrast: true);

    expect(vDark.colorScheme.surface, Colors.black);
    expect(vDark.colorScheme.onSurface, Colors.white);
    expect(vLight.colorScheme.surface, Colors.white);
    expect(vLight.colorScheme.onSurface, Colors.black);
    expect(buildTheme().colorScheme.surface, isNot(Colors.black));
  });
}
