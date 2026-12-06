/// Anticipation du soleil : le rayonnement prévu des prochaines heures chauffe les pièces vitrées.
/// Le calcul est une estimation avec une hypothèse écrite en clair (un gain par 100 W/m² et par
/// heure) ; il aide à décider, il ne commande aucun appareil.
library;

import 'outdoor_now.dart';

/// Heures regardées à partir de l'heure en cours.
const sunWindowHours = 4;

/// Rayonnement en dessous duquel une heure ne compte pas, en W/m² (ciel couvert, soleil bas).
const sunMinRadiation = 120.0;

/// Hypothèse : degrés gagnés par une pièce vitrée pour une heure à 100 W/m². À régler par pièce
/// quand Home saura mesurer l'écart réel.
const sunRisePer100 = 0.12;

/// Gain maximum annoncé : au-delà, l'estimation n'a plus de sens.
const sunRiseMax = 4.0;

/// Gain en dessous duquel Home ne dit rien, en °C.
const sunRiseMinShown = 0.5;

/// Température de la pièce à partir de laquelle on conseille de se protéger du soleil, en °C.
const sunHotAt = 24.0;

/// Ce que Home conseille.
enum SunAction {
  /// Chauffage en marche : baisser la consigne ou l'arrêter, le soleil va suffire.
  lowerHeating,

  /// Rien ne chauffe : le soleil apporte de la chaleur gratuite, ne rien allumer.
  keepOff,

  /// La pièce va devenir chaude : fermer un store ou un Velux, aérer plus tard.
  shade,
}

class SunGainAdvice {
  const SunGainAdvice({
    required this.action,
    required this.expectedRise,
    required this.peakAt,
    required this.peakRadiation,
    required this.until,
  });

  final SunAction action;

  /// Hausse attendue de la température de la pièce, en °C.
  final double expectedRise;

  /// Heure du plus fort rayonnement de la fenêtre regardée.
  final DateTime peakAt;
  final double peakRadiation;

  /// Fin de la fenêtre regardée.
  final DateTime until;
}

/// Conseil pour une pièce à la température [pRoomTemp] à l'instant [pNow], d'après les heures
/// prévues [pHours] (aujourd'hui puis demain, dans l'ordre). Null sans rayonnement connu, quand
/// le gain reste sous [sunRiseMinShown], ou quand rien ne justifie un conseil.
///
/// [pHeating] : un poêle ou une clim chauffe la pièce. [pComfortMax] : température haute du
/// confort. [pGain] : degrés par heure et par 100 W/m².
SunGainAdvice? sunGainAdvice({
  required List<HourForecast> pHours,
  required DateTime pNow,
  required double pRoomTemp,
  required bool pHeating,
  double pComfortMax = 22.0,
  double pGain = sunRisePer100,
}) {
  final vFrom = DateTime(pNow.year, pNow.month, pNow.day, pNow.hour);
  final vUntil = vFrom.add(const Duration(hours: sunWindowHours));
  var vSum = 0.0;
  HourForecast? vPeak;
  for (final vHour in pHours) {
    final vRadiation = vHour.radiation;
    if (vRadiation == null || vHour.at.isBefore(vFrom) || !vHour.at.isBefore(vUntil)) {
      continue;
    }
    if (vRadiation < sunMinRadiation) {
      continue;
    }
    vSum += vRadiation / 100 * pGain;
    if (vPeak == null || vRadiation > vPeak.radiation!) {
      vPeak = vHour;
    }
  }
  if (vPeak == null) {
    return null;
  }
  final vRise = vSum > sunRiseMax ? sunRiseMax : vSum;
  if (vRise < sunRiseMinShown) {
    return null;
  }
  final vProjected = pRoomTemp + vRise;
  final SunAction vAction;
  if (pHeating && vProjected > pComfortMax) {
    vAction = SunAction.lowerHeating;
  } else if (!pHeating && vProjected >= sunHotAt) {
    vAction = SunAction.shade;
  } else if (!pHeating && pRoomTemp < pComfortMax) {
    vAction = SunAction.keepOff;
  } else {
    return null;
  }

  return SunGainAdvice(
    action: vAction,
    expectedRise: vRise,
    peakAt: vPeak.at,
    peakRadiation: vPeak.radiation!,
    until: vUntil,
  );
}
