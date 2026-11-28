/// Outils du planning : ce qui est prévu un jour donné, prochain début de confort d'une pièce,
/// copie d'un jour ou d'un planning, plage de jours de repos. Ils ne font que lire ou recopier des
/// plages que Home connaît déjà.
library;

import 'comfort.dart';
import 'house_calendar.dart';
import 'plan.dart';

/// Un changement de profil dans la journée : à partir de [minute] (0 à 1439), le profil [profile].
class DayChange {
  const DayChange({required this.minute, required this.profile});

  final int minute;
  final ProfileKind profile;
}

/// Ce que le planning ferait le jour [pDay] : le profil à minuit, puis chaque changement. Les
/// jours fériés et de télétravail du [pCalendar] sont pris en compte comme pour le vrai plan.
List<DayChange> daySimulation(
  List<ScheduleSlot> pSlots,
  DateTime pDay, {
  HouseCalendar? pCalendar,
  ProfileKind pFallback = ProfileKind.eco,
}) {
  final vDay = DateTime(pDay.year, pDay.month, pDay.day);
  final vHasRemote = pSlots.any((pSlot) => pSlot.weekdays.contains(remoteDayKey));
  final vKey = pCalendar?.keyOf(vDay, pHasRemoteSlots: vHasRemote) ?? vDay.weekday;
  final vMinutes = {
    for (final vSlot in pSlots)
      if (vSlot.weekdays.contains(vKey)) vSlot.minute,
  }.toList()..sort();
  ProfileKind at(int pMinute) => profileAt(
    pSlots,
    DateTime(vDay.year, vDay.month, vDay.day, pMinute ~/ 60, pMinute % 60),
    pFallback: pFallback,
    pCalendar: pCalendar,
  );
  final rChanges = [DayChange(minute: 0, profile: at(0))];
  for (final vMinute in vMinutes) {
    final vProfile = at(vMinute);
    if (vMinute > 0 && vProfile != rChanges.last.profile) {
      rChanges.add(DayChange(minute: vMinute, profile: vProfile));
    }
  }

  return rChanges;
}

/// Prochain début de confort de la pièce après [pNow], aujourd'hui ou demain ; null sans plage de
/// confort dans les deux jours. C'est l'heure où la pièce doit être chaude : le réveil en douceur
/// s'y cale, jour de semaine, férié ou télétravail compris.
DateTime? nextComfortStart(Room pRoom, DateTime pNow, HouseCalendar pCalendar) {
  for (var vOffset = 0; vOffset <= 1; vOffset++) {
    final vDay = DateTime(pNow.year, pNow.month, pNow.day + vOffset);
    final vChanges = daySimulation(pRoom.schedule, vDay, pCalendar: pCalendar);
    for (var vIndex = 1; vIndex < vChanges.length; vIndex++) {
      final vStart = DateTime(vDay.year, vDay.month, vDay.day, 0, vChanges[vIndex].minute);
      if (vChanges[vIndex].profile == ProfileKind.comfort && vStart.isAfter(pNow)) {
        return vStart;
      }
    }
  }

  return null;
}

/// Recopie les plages du jour [pFrom] (1 à 7, ou [remoteDayKey]) sur les jours [pTo] : les plages
/// de ces jours sont remplacées. Un jour de départ absent de [pTo] n'est pas touché.
List<ScheduleSlot> copyDay(List<ScheduleSlot> pSlots, int pFrom, Set<int> pTo) {
  final vTargets = {...pTo}..remove(pFrom);
  if (vTargets.isEmpty) {
    return pSlots;
  }

  return [
    for (final vSlot in pSlots)
      if (vSlot.weekdays.difference(vTargets).isNotEmpty)
        ScheduleSlot(
          weekdays: vSlot.weekdays.difference(vTargets),
          minute: vSlot.minute,
          profile: vSlot.profile,
        ),
    for (final vSlot in pSlots)
      if (vSlot.weekdays.contains(pFrom))
        ScheduleSlot(weekdays: vTargets, minute: vSlot.minute, profile: vSlot.profile),
  ];
}

/// Nombre maximal de jours d'une plage de repos : de quoi couvrir des vacances scolaires, sans
/// écrire une année entière par erreur.
const restRangeMax = 70;

/// Marque comme jours de repos tous les jours de [pFrom] à [pTo] inclus, par exemple des vacances
/// scolaires : le planning du week-end s'y applique. Renvoie le calendrier inchangé si la plage est
/// à l'envers ou dépasse [restRangeMax] jours.
HouseCalendar restRange(HouseCalendar pCalendar, DateTime pFrom, DateTime pTo) {
  final vFrom = DateTime(pFrom.year, pFrom.month, pFrom.day);
  final vTo = DateTime(pTo.year, pTo.month, pTo.day);
  if (vTo.isBefore(vFrom) || vTo.difference(vFrom).inDays + 1 > restRangeMax) {
    return pCalendar;
  }
  final vOverrides = {...pCalendar.overrides};
  for (var vDay = vFrom; !vDay.isAfter(vTo); vDay = DateTime(vDay.year, vDay.month, vDay.day + 1)) {
    vOverrides[vDay] = DayOverride.rest;
  }

  return pCalendar.copyWith(overrides: vOverrides);
}
