/// Air chaud en hauteur : l'écart entre un capteur haut et un capteur bas d'une même pièce. Sous
/// cinq mètres de plafond, l'air chaud monte et le chauffage au sol peut ne pas servir à celui qui
/// est assis.
library;

import 'reading.dart';

/// Un relevé plus vieux que cela ne dit plus rien de la pièce.
const stratFresh = Duration(minutes: 90);

/// Écart de hauteur minimum entre les deux capteurs, en mètres.
const stratMinHeightGap = 1.0;

/// Écart de température à partir duquel Home le signale, en °C.
const stratNoticeGap = 2.0;

/// Écart à partir duquel l'air en hauteur est franchement plus chaud, en °C.
const stratStrongGap = 4.0;

enum StratLevel { even, warmAbove, strongAbove }

class Stratification {
  const Stratification({
    required this.gap,
    required this.perMetre,
    required this.level,
    required this.highTemp,
    required this.lowTemp,
  });

  /// Haut moins bas, en °C ; négatif quand le bas est plus chaud.
  final double gap;

  /// Écart par mètre de hauteur, en °C.
  final double perMetre;
  final StratLevel level;
  final double highTemp;
  final double lowTemp;
}

/// Écart entre le capteur haut ([pHigh], à [pHighM] mètres) et le bas ([pLow], à [pLowM]), à
/// l'instant [pNow]. Null quand un relevé manque ou date de plus de [stratFresh], ou quand les
/// deux capteurs sont à moins de [stratMinHeightGap] l'un de l'autre.
Stratification? stratification({
  required Reading? pHigh,
  required double pHighM,
  required Reading? pLow,
  required double pLowM,
  required DateTime pNow,
}) {
  if (pHigh == null || pLow == null) {
    return null;
  }
  if (pNow.difference(pHigh.at) > stratFresh || pNow.difference(pLow.at) > stratFresh) {
    return null;
  }
  final vHeight = pHighM - pLowM;
  if (vHeight < stratMinHeightGap) {
    return null;
  }
  final vGap = pHigh.temp - pLow.temp;

  return Stratification(
    gap: vGap,
    perMetre: vGap / vHeight,
    level: vGap >= stratStrongGap
        ? StratLevel.strongAbove
        : vGap >= stratNoticeGap
        ? StratLevel.warmAbove
        : StratLevel.even,
    highTemp: pHigh.temp,
    lowTemp: pLow.temp,
  );
}
