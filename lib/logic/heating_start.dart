/// Heure à laquelle lancer le chauffage d'une pièce pour qu'elle soit à sa température de confort
/// au début de la plage, d'après le temps de chauffe mesuré dans cette pièce. Sans montée mesurée,
/// aucune heure n'est inventée.
library;

import 'comfort.dart';
import 'energy_insights.dart';
import 'house_calendar.dart';
import 'insights.dart';
import 'plan.dart';

/// Une plage de confort à venir et l'heure où chauffer pour l'atteindre.
class HeatingStart {
  const HeatingStart({
    required this.slotAt,
    required this.startAt,
    required this.lead,
    required this.rise,
  });

  /// Début de la plage de confort.
  final DateTime slotAt;

  /// Heure conseillée pour lancer le chauffage.
  final DateTime startAt;

  /// Avance prise sur la plage.
  final Duration lead;

  /// Degrés à gagner entre la plage d'avant et le confort.
  final double rise;
}

/// Prochaine plage de confort de la pièce dans les 24 heures qui suivent [pNow], quand elle suit un
/// profil plus frais. La température de départ est celle du profil d'avant, ou [pCurrentTemp] si
/// elle est plus basse. Null sans plage, sans degré à gagner ou sans temps de chauffe mesuré.
HeatingStart? heatingStart({
  required Room pRoom,
  required HeatingTime? pTime,
  required DateTime pNow,
  HouseCalendar? pCalendar,
  double? pCurrentTemp,
}) {
  final vHasRemote = pRoom.schedule.any((pSlot) => pSlot.weekdays.contains(remoteDayKey));
  final vCandidates = <DateTime>[];
  for (var vDay = 0; vDay <= 1; vDay++) {
    final vDate = DateTime(pNow.year, pNow.month, pNow.day + vDay);
    final vKey = pCalendar?.keyOf(vDate, pHasRemoteSlots: vHasRemote) ?? vDate.weekday;
    for (final vSlot in pRoom.schedule) {
      if (vSlot.profile != ProfileKind.comfort || !vSlot.weekdays.contains(vKey)) {
        continue;
      }
      final vAt = DateTime(vDate.year, vDate.month, vDate.day, 0, vSlot.minute);
      if (vAt.isAfter(pNow) && vAt.difference(pNow) <= const Duration(hours: 24)) {
        vCandidates.add(vAt);
      }
    }
  }
  if (vCandidates.isEmpty) {
    return null;
  }
  vCandidates.sort();
  for (final vAt in vCandidates) {
    final vBefore = profileAt(
      pRoom.schedule,
      vAt.subtract(const Duration(minutes: 1)),
      pCalendar: pCalendar,
    );
    if (vBefore == ProfileKind.comfort) {
      continue;
    }
    var vStart = pRoom.targets.of(vBefore);
    if (pCurrentTemp != null && pCurrentTemp < vStart) {
      vStart = pCurrentTemp;
    }
    final vRise = pRoom.targets.comfort - vStart;
    final vLead = preheatLead(pTime, vRise);
    if (vLead == null) {
      return null;
    }

    return HeatingStart(slotAt: vAt, startAt: vAt.subtract(vLead), lead: vLead, rise: vRise);
  }

  return null;
}
