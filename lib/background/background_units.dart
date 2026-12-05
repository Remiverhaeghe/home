import 'dart:io';

import '../logic/appearance.dart';
import '../logic/units.dart';
import '../storage/appearance_store.dart';

/// Unités choisies dans l'apparence, pour les textes écrits hors de l'appli (notifications) : le
/// service n'a pas de contexte d'écran, il relit le fichier. Sans fichier lisible, °C et 24 h.
Future<Units> backgroundUnits(Directory pFolder) async {
  try {
    final vSettings = await FileAppearanceStore(File('${pFolder.path}/apparence.json')).load();

    return Units(
      temperature: vSettings.temperatureUnit,
      clock12h: vSettings.clock12h,
      pLocale: vSettings.language.code,
    );
  } on Object {
    return Units();
  }
}
