@Tags(['captures'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'captures_test.dart' show captureScreen, loadCaptureFonts, openCaptureApp;
import 'flow_crawler.dart';

/// Parcours de l'appli sur la maison fictive : chaque écran atteint est photographié et son lien
/// avec l'écran d'où l'on vient est noté dans `png/flow.json`, pour dessiner le parcours.
void main() {
  setUpAll(() async {
    WidgetsApp.debugAllowBannerOverride = false;
    await loadCaptureFonts();
  });

  testWidgets(
    'parcours de l\'appli sur la maison fictive',
    timeout: const Timeout(Duration(minutes: 25)),
    (pTester) async {
      debugDisableShadows = false;
      await openCaptureApp(pTester, pTab: 0, pWeather: true, pNow: DateTime(2026, 12, 6, 10));

      await crawlScreens(pTester, captureScreen);
      // Remis avant le contrôle des variables de dessin, fait avant les addTearDown
      debugDisableShadows = true;
    },
  );
}
