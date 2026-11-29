/// Journée type d'un capteur : la température moyenne de chaque heure, les jours de semaine d'un
/// côté, le week-end de l'autre, sur les derniers jours. Montre à quelle heure la pièce se réchauffe
/// et si le week-end ne suit pas le même rythme.
library;

import 'reading.dart';

/// Moyenne d'une heure ; null quand moins de [typicalMinReadings] relevés y tombent.
const typicalMinReadings = 2;

/// Au moins ce nombre d'heures renseignées pour qu'une courbe soit tracée.
const typicalMinHours = 12;

class TypicalDay {
  const TypicalDay({
    required this.weekday,
    required this.weekend,
    required this.weekdayDays,
    required this.weekendDays,
  });

  /// Température moyenne de chaque heure (0 à 23), null sans assez de relevés.
  final List<double?> weekday;
  final List<double?> weekend;

  /// Nombre de jours dont les relevés ont servi.
  final int weekdayDays;
  final int weekendDays;

  bool get hasWeekday => weekday.whereType<double>().length >= typicalMinHours;
  bool get hasWeekend => weekend.whereType<double>().length >= typicalMinHours;
}

bool _isWeekend(DateTime pAt) => pAt.weekday == DateTime.saturday || pAt.weekday == DateTime.sunday;

List<double?> _hours(List<List<double>> pByHour) => [
  for (final vValues in pByHour)
    vValues.length < typicalMinReadings
        ? null
        : vValues.reduce((pA, pB) => pA + pB) / vValues.length,
];

/// Journée type sur les [pDays] derniers jours avant [pNow] ; null quand ni la semaine ni le
/// week-end n'ont assez d'heures renseignées.
TypicalDay? typicalDay(List<Reading> pReadings, DateTime pNow, {int pDays = 30}) {
  final vSince = pNow.subtract(Duration(days: pDays));
  final vWeekday = List.generate(24, (_) => <double>[]);
  final vWeekend = List.generate(24, (_) => <double>[]);
  final vWeekdayDays = <String>{};
  final vWeekendDays = <String>{};
  for (final vReading in pReadings) {
    if (vReading.at.isBefore(vSince) || vReading.at.isAfter(pNow)) {
      continue;
    }
    final vKey = '${vReading.at.year}-${vReading.at.month}-${vReading.at.day}';
    if (_isWeekend(vReading.at)) {
      vWeekend[vReading.at.hour].add(vReading.temp);
      vWeekendDays.add(vKey);
    } else {
      vWeekday[vReading.at.hour].add(vReading.temp);
      vWeekdayDays.add(vKey);
    }
  }
  final vResult = TypicalDay(
    weekday: _hours(vWeekday),
    weekend: _hours(vWeekend),
    weekdayDays: vWeekdayDays.length,
    weekendDays: vWeekendDays.length,
  );

  return vResult.hasWeekday || vResult.hasWeekend ? vResult : null;
}
