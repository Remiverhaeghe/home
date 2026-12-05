/// Phase de la lune d'après la date : âge dans le mois lunaire, part éclairée et nom de la phase.
/// Un calcul simple à partir d'une nouvelle lune connue, exact à quelques heures près, sans réseau.
library;

import 'dart:math' as math;

/// Durée moyenne d'une lunaison, en jours.
const synodicMonth = 29.530588853;

/// Une nouvelle lune de référence (6 janvier 2000, 18 h 14 UTC).
final _referenceNewMoon = DateTime.utc(2000, 1, 6, 18, 14);

enum MoonPhaseName {
  newMoon,
  waxingCrescent,
  firstQuarter,
  waxingGibbous,
  fullMoon,
  waningGibbous,
  lastQuarter,
  waningCrescent,
}

class MoonPhase {
  const MoonPhase({required this.age, required this.fraction, required this.name});

  /// Jours depuis la dernière nouvelle lune, de 0 à [synodicMonth].
  final double age;

  /// Part du disque éclairée, de 0 (nouvelle lune) à 1 (pleine lune).
  final double fraction;
  final MoonPhaseName name;

  /// Le disque grandit : éclairé à droite dans l'hémisphère nord.
  bool get waxing => age < synodicMonth / 2;

  /// Part du tour de la lunaison, de 0 à 1.
  double get cycle => age / synodicMonth;
}

MoonPhase moonPhase(DateTime pAt) {
  final vDays = pAt.toUtc().difference(_referenceNewMoon).inSeconds / 86400;
  final vAge = ((vDays % synodicMonth) + synodicMonth) % synodicMonth;
  final vCycle = vAge / synodicMonth;

  return MoonPhase(
    age: vAge,
    fraction: (1 - math.cos(2 * math.pi * vCycle)) / 2,
    name: MoonPhaseName.values[((vCycle * 8) + 0.5).floor() % 8],
  );
}

/// Prochaine pleine lune après [pFrom] (à quelques heures près, comme [moonPhase]).
DateTime nextFullMoon(DateTime pFrom) {
  final vAge = moonPhase(pFrom).age;
  final vDays = vAge < synodicMonth / 2
      ? synodicMonth / 2 - vAge
      : synodicMonth * 1.5 - vAge;

  return pFrom.add(Duration(minutes: (vDays * 24 * 60).round()));
}
