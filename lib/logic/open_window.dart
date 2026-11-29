/// Fenêtre peut-être restée ouverte : la température d'une pièce chute vite puis reste basse plus de
/// 30 minutes. Un soupçon à vérifier, pas un constat : une porte ouverte sur le froid ou un volet
/// levé donnent la même courbe.
library;

import 'reading.dart';
import 'window_rules.dart';

/// Seuils de départ, réglables dans les réglages (voir `window_rules.dart`).
const openDropDegrees = defaultWindowDrop;
const openWithinMinutes = defaultWindowWithin;
const openMinMinutes = defaultWindowMin;

class OpenWindow {
  const OpenWindow({
    required this.since,
    required this.drop,
    required this.minutes,
    required this.ongoing,
  });

  /// Début de la chute.
  final DateTime since;

  /// Chute mesurée, en °C.
  final double drop;

  /// Durée passée sous le niveau d'avant la chute.
  final int minutes;

  /// Vrai quand la température n'est pas encore remontée au dernier relevé.
  final bool ongoing;
}

/// Soupçons trouvés dans les relevés de [pReadings] (du plus ancien au plus récent) sur les
/// [pHours] dernières heures avant [pNow]. Une reprise de chauffe (retour à moins de 0,5 °C du
/// niveau d'avant) termine l'épisode.
List<OpenWindow> openWindows(
  List<Reading> pReadings,
  DateTime pNow, {
  int pHours = 24,
  WindowRules? pRules,
}) {
  final vRules = pRules ?? activeWindowRules;
  final vFrom = pNow.subtract(Duration(hours: pHours));
  final vReadings = [
    for (final vReading in pReadings)
      if (!vReading.at.isBefore(vFrom) && !vReading.at.isAfter(pNow)) vReading,
  ];
  final rFound = <OpenWindow>[];
  var vIndex = 0;
  while (vIndex < vReadings.length - 1) {
    final vStart = vReadings[vIndex];
    var vDrop = 0.0;
    var vEnd = -1;
    for (var vNext = vIndex + 1; vNext < vReadings.length; vNext++) {
      if (vReadings[vNext].at.difference(vStart.at).inMinutes > vRules.withinMinutes) {
        break;
      }
      final vFall = vStart.temp - vReadings[vNext].temp;
      if (vFall >= vRules.dropDegrees && vFall > vDrop) {
        vDrop = vFall;
        vEnd = vNext;
      }
    }
    if (vEnd < 0) {
      vIndex++;
      continue;
    }
    // L'épisode dure tant que la température reste sous le niveau d'avant la chute
    var vLast = vEnd;
    var vRecovered = false;
    for (var vNext = vEnd + 1; vNext < vReadings.length; vNext++) {
      if (vReadings[vNext].temp >= vStart.temp - 0.5) {
        vRecovered = true;
        break;
      }
      vLast = vNext;
    }
    final vMinutes = vReadings[vLast].at.difference(vStart.at).inMinutes;
    if (vMinutes >= vRules.minMinutes) {
      rFound.add(
        OpenWindow(since: vStart.at, drop: vDrop, minutes: vMinutes, ongoing: !vRecovered),
      );
    }
    vIndex = vLast + 1;
  }

  return rFound;
}
