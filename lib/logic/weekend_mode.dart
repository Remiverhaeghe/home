/// Mode week-end : en un geste, le prochain samedi et dimanche suivent le planning d'un jour de
/// repos (ou d'un jour normal) sans toucher au planning de la semaine. Passe par les décisions de
/// date du calendrier de la maison.
library;

import 'house_calendar.dart';

/// Le samedi et le dimanche à minuit : ceux du week-end en cours si [pNow] tombe dessus, sinon ceux
/// du prochain.
({DateTime saturday, DateTime sunday}) comingWeekend(DateTime pNow) {
  final vToday = DateTime(pNow.year, pNow.month, pNow.day);
  final vToSaturday = vToday.weekday == DateTime.sunday
      ? -1
      : (DateTime.saturday - vToday.weekday) % 7;
  final vSaturday = DateTime(vToday.year, vToday.month, vToday.day + vToSaturday);

  return (
    saturday: vSaturday,
    sunday: DateTime(vSaturday.year, vSaturday.month, vSaturday.day + 1),
  );
}

/// Le calendrier avec le week-end à venir décidé comme [pKind]. Les dates déjà passées ne sont pas
/// gardées : la liste des décisions ne grossit pas indéfiniment.
HouseCalendar withWeekend(HouseCalendar pCalendar, DayOverride pKind, DateTime pNow) {
  final vWeekend = comingWeekend(pNow);
  final vToday = DateTime(pNow.year, pNow.month, pNow.day);
  final vOverrides = {
    for (final vEntry in pCalendar.overrides.entries)
      if (!vEntry.key.isBefore(vToday)) vEntry.key: vEntry.value,
  };
  vOverrides[vWeekend.saturday] = pKind;
  vOverrides[vWeekend.sunday] = pKind;

  return pCalendar.copyWith(overrides: vOverrides);
}

/// Le week-end à venir n'est plus décidé à la main : il retrouve les règles ordinaires.
HouseCalendar withoutWeekend(HouseCalendar pCalendar, DateTime pNow) {
  final vWeekend = comingWeekend(pNow);

  return pCalendar.copyWith(
    overrides: {
      for (final vEntry in pCalendar.overrides.entries)
        if (vEntry.key != vWeekend.saturday && vEntry.key != vWeekend.sunday)
          vEntry.key: vEntry.value,
    },
  );
}

/// Ce que le week-end à venir est actuellement décidé à la main : un même choix pour les deux jours,
/// sinon null.
DayOverride? weekendDecision(HouseCalendar pCalendar, DateTime pNow) {
  final vWeekend = comingWeekend(pNow);
  final vSaturday = pCalendar.overrides[vWeekend.saturday];

  return vSaturday != null && vSaturday == pCalendar.overrides[vWeekend.sunday] ? vSaturday : null;
}
