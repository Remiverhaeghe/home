/// Cause probable d'un capteur qui répond mal, d'après ce que l'appli sait de lui : la pile
/// annoncée et la force du signal des dernières 24 heures. Une hypothèse à vérifier, pas un constat.
library;

import 'read_health.dart';
import 'signal_notes.dart';
import 'tp357.dart';

/// Causes proposées, de la plus claire à la moins sûre.
enum SilentCause {
  /// Le capteur annonce une pile faible.
  lowBattery,

  /// Aucune annonce vue depuis 24 heures : trop loin, éteint ou sans pile.
  notSeen,

  /// Le signal est faible : capteur trop loin du téléphone.
  weakSignal,

  /// Le signal est bon et la pile aussi : le problème vient sans doute du téléphone.
  phone,
}

/// Cause probable pour un capteur dont la liaison est [pLink] ; null quand elle est bonne ou qu'elle
/// n'a pas encore été jugée.
SilentCause? silentCause({
  required LinkQuality? pLink,
  required SignalSummary pSignal,
  required Tp357Battery? pBattery,
}) {
  if (pLink == null || pLink == LinkQuality.good) {
    return null;
  }
  if (pBattery == Tp357Battery.low) {
    return SilentCause.lowBattery;
  }
  if (pSignal.samples == 0) {
    return SilentCause.notSeen;
  }
  if (pSignal.quality == SignalQuality.weak) {
    return SilentCause.weakSignal;
  }

  return SilentCause.phone;
}
