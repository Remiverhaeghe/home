import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/app.dart';
import 'package:home/logic/appearance.dart';
import 'package:home/state/appearance_controller.dart';
import 'package:home/state/sensors_controller.dart';
import 'package:home/storage/appearance_store.dart';
import 'package:home/storage/sensor_store.dart';

void main() {
  Future<ThemeMode?> modeAt(WidgetTester pTester, DateTime pNow, ThemeChoice pChoice) async {
    final vAppearance = AppearanceController(
      MemoryAppearanceStore(AppearanceSettings(theme: pChoice)),
    );
    await vAppearance.load();
    await pTester.pumpWidget(
      HomeApp(
        startTab: 1,
        controller: SensorsController(MemorySensorStore()),
        appearance: vAppearance,
        clock: () => pNow,
      ),
    );
    await pTester.pump();

    return pTester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode;
  }

  testWidgets('le thème horaire est sombre la nuit', (pTester) async {
    expect(await modeAt(pTester, DateTime(2026, 11, 29, 22), ThemeChoice.schedule), ThemeMode.dark);
  });

  testWidgets('le thème horaire est clair le jour', (pTester) async {
    expect(
      await modeAt(pTester, DateTime(2026, 11, 29, 12), ThemeChoice.schedule),
      ThemeMode.light,
    );
  });

  testWidgets('un thème fixe ne dépend pas de l\'heure', (pTester) async {
    expect(await modeAt(pTester, DateTime(2026, 11, 29, 12), ThemeChoice.dark), ThemeMode.dark);
  });
}
