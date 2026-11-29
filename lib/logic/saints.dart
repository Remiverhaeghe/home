/// Saint du jour et fêtes du jour : prénoms du calendrier catholique en France, fêtes mobiles de
/// l'année calculées (Pâques et ce qui en dépend) et quelques fêtes civiles.
library;

import 'saints_data.dart';

/// Dimanche de Pâques de l'année [pYear] (calendrier grégorien, algorithme de Meeus).
DateTime easterSunday(int pYear) {
  final vA = pYear % 19;
  final vB = pYear ~/ 100;
  final vC = pYear % 100;
  final vD = vB ~/ 4;
  final vE = vB % 4;
  final vF = (vB + 8) ~/ 25;
  final vG = (vB - vF + 1) ~/ 3;
  final vH = (19 * vA + vB - vD - vG + 15) % 30;
  final vI = vC ~/ 4;
  final vK = vC % 4;
  final vL = (32 + 2 * vE + 2 * vI - vH - vK) % 7;
  final vM = (vA + 11 * vH + 22 * vL) ~/ 451;
  final vMonth = (vH + vL - 7 * vM + 114) ~/ 31;
  final vDay = (vH + vL - 7 * vM + 114) % 31 + 1;

  return DateTime(pYear, vMonth, vDay);
}

bool _sameDay(DateTime pA, DateTime pB) =>
    pA.year == pB.year && pA.month == pB.month && pA.day == pB.day;

/// Le prénom ou la fête du calendrier pour ce jour. Le 29 février n'existe que les années
/// bissextiles ; les autres années, le 28 porte déjà son nom.
String saintOfDay(DateTime pDay) => saintsByMonth[pDay.month - 1][pDay.day - 1];

/// Fêtes du jour hors calendrier des saints (mobiles et civiles), dans l'ordre de l'année ; vide
/// la plupart des jours.
List<String> feastsOfDay(DateTime pDay) {
  final vEaster = easterSunday(pDay.year);
  DateTime after(int pDays) => DateTime(vEaster.year, vEaster.month, vEaster.day + pDays);
  final vRelative = <(int, String)>[
    (-46, 'Mercredi des Cendres'),
    (-7, 'Dimanche des Rameaux'),
    (-2, 'Vendredi saint'),
    (0, 'Pâques'),
    (1, 'Lundi de Pâques'),
    (39, 'Ascension'),
    (49, 'Pentecôte'),
    (50, 'Lundi de Pentecôte'),
  ];
  final rFeasts = <String>[
    if (pDay.month == 1 && pDay.day == 1) 'Jour de l\'An',
    for (final (vOffset, vName) in vRelative)
      if (_sameDay(pDay, after(vOffset))) vName,
    if (pDay.month == 5 && pDay.day == 1) 'Fête du Travail',
    if (pDay.month == 5 && pDay.day == 8) 'Victoire 1945',
    if (_sameDay(pDay, _mothersDay(pDay.year))) 'Fête des mères',
    if (_sameDay(pDay, _fathersDay(pDay.year))) 'Fête des pères',
    if (pDay.month == 7 && pDay.day == 14) 'Fête nationale',
    if (pDay.month == 11 && pDay.day == 11) 'Armistice 1918',
  ];

  return rFeasts;
}

/// Dernier dimanche de mai, ou le premier de juin si la Pentecôte y tombe.
DateTime _mothersDay(int pYear) {
  var vDay = DateTime(pYear, 5, 31);
  while (vDay.weekday != DateTime.sunday) {
    vDay = DateTime(pYear, 5, vDay.day - 1);
  }
  final vPentecost = easterSunday(pYear);
  final vPentecostDay = DateTime(vPentecost.year, vPentecost.month, vPentecost.day + 49);
  if (_sameDay(vDay, vPentecostDay)) {
    return DateTime(pYear, 6, 7);
  }

  return vDay;
}

/// Troisième dimanche de juin.
DateTime _fathersDay(int pYear) {
  var vDay = DateTime(pYear, 6, 1);
  while (vDay.weekday != DateTime.sunday) {
    vDay = DateTime(pYear, 6, vDay.day + 1);
  }

  return DateTime(pYear, 6, vDay.day + 14);
}
