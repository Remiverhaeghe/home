/// Qualité de la liaison avec un capteur, d'après ses tours de relevé des sept derniers jours : un
/// feu vert, orange ou rouge qui dit « ce capteur répond » sans lire un journal.
library;

import 'read_health.dart';

enum LinkLevel { good, shaky, lost, unknown }

/// Part de tours réussis en dessous de laquelle la liaison est fragile.
const linkShakyBelow = 0.85;

/// Part de tours réussis en dessous de laquelle le capteur est perdu.
const linkLostBelow = 0.4;

/// Tours manqués d'affilée à partir desquels le capteur est perdu, même si la semaine était bonne.
const linkLostStreak = 6;

/// Niveau de liaison d'un capteur à l'instant [pNow] ; inconnu tant qu'aucun tour n'est compté.
LinkLevel linkLevel(SensorHealth pHealth, DateTime pNow) {
  final vRate = pHealth.rateOver(7, pNow);
  if (vRate == null) {
    return LinkLevel.unknown;
  }
  if (pHealth.streak >= linkLostStreak || vRate < linkLostBelow) {
    return LinkLevel.lost;
  }

  return vRate < linkShakyBelow ? LinkLevel.shaky : LinkLevel.good;
}
