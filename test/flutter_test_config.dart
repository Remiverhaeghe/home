import 'dart:async';

import 'package:home/ui/dashboard_sun_card.dart';

/// Exécuté avant chaque fichier de test : l'animation du ciel tourne sans fin, ce qui empêcherait
/// `pumpAndSettle` de se terminer.
Future<void> testExecutable(FutureOr<void> Function() pTestMain) async {
  skyAnimationEnabled = false;
  await pTestMain();
}
