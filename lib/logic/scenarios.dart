/// Scénarios en un geste : départ, retour, télétravail du jour. Ils ne font que régler des choses
/// que Home sait déjà faire (mode vacances, calendrier) ; les règles restent dans leurs fichiers.
library;

import 'alerts.dart';
import 'boost.dart';
import 'house_calendar.dart';
import 'plan.dart';
import 'vacation.dart';

DateTime _dayOf(DateTime pAt) => DateTime(pAt.year, pAt.month, pAt.day);

/// Absence qui commence aujourd'hui et dure jusqu'au matin du jour de retour [pReturnDay]. Null
/// quand ce jour n'est pas après [pNow] : il n'y a rien à programmer.
VacationMode? departure(DateTime pNow, DateTime pReturnDay) {
  final vUntil = _dayOf(pReturnDay);
  if (!vUntil.isAfter(pNow)) {
    return null;
  }

  return VacationMode(from: _dayOf(pNow), until: vUntil);
}

/// Aujourd'hui est-il un jour de télétravail, par le calendrier ou par décision du jour ?
bool isRemoteToday(HouseCalendar pCalendar, DateTime pNow) =>
    pCalendar.kindOf(pNow) == DayKind.remote;

/// Le jour [pDay] est-il un jour de télétravail ?
bool isRemoteOn(HouseCalendar pCalendar, DateTime pDay) => pCalendar.kindOf(pDay) == DayKind.remote;

/// Bascule le télétravail du jour [pDay] : un jour de télétravail devient un jour normal, un autre
/// devient un jour de télétravail. Seule cette date est touchée.
HouseCalendar toggleRemoteDay(HouseCalendar pCalendar, DateTime pDay) => pCalendar.copyWith(
  overrides: {
    ...pCalendar.overrides,
    _dayOf(pDay): isRemoteOn(pCalendar, pDay) ? DayOverride.normal : DayOverride.remote,
  },
);

/// Bascule le télétravail d'aujourd'hui.
HouseCalendar toggleRemoteToday(HouseCalendar pCalendar, DateTime pNow) =>
    toggleRemoteDay(pCalendar, pNow);

/// Lendemain de [pNow], à minuit.
DateTime tomorrowOf(DateTime pNow) => DateTime(pNow.year, pNow.month, pNow.day + 1);

/// Heure où se termine la soirée avec des invités.
const guestsEndMinute = 23 * 60 + 30;

/// Durée de la soirée avec des invités : jusqu'à 23 h 30, au moins [guestsMinMinutes].
const guestsMinMinutes = 120;

int guestsMinutes(DateTime pNow) {
  final vEnd = DateTime(pNow.year, pNow.month, pNow.day, 0, guestsEndMinute);
  final vMinutes = vEnd.difference(pNow).inMinutes;

  return vMinutes < guestsMinMinutes ? guestsMinMinutes : vMinutes;
}

/// Des invités sont-ils annoncés, d'après les coups de chaud « invités » en cours ?
bool isGuestsOn(List<Boost> pBoosts, DateTime pNow) =>
    activeBoosts(pBoosts, pNow).values.any((pBoost) => pBoost.kind == BoostKind.guest);

/// Heure du matin où la nuit se termine : celle du planning de départ (7 h).
const nightEndMinute = 420;

/// Prochain réveil strictement après [pNow].
DateTime nightEnd(DateTime pNow) {
  final vToday = DateTime(pNow.year, pNow.month, pNow.day, 0, nightEndMinute);

  return vToday.isAfter(pNow)
      ? vToday
      : DateTime(pNow.year, pNow.month, pNow.day + 1, 0, nightEndMinute);
}

/// Une consigne de nuit par pièce, jusqu'au prochain réveil : la température « nuit » de chaque
/// pièce remplace son planning pour cette nuit seulement.
List<Boost> nightBoosts(List<Room> pRooms, DateTime pNow) => [
  for (final vRoom in pRooms)
    Boost(
      host: vRoom.acHost,
      kind: BoostKind.night,
      temp: vRoom.targets.night,
      until: nightEnd(pNow),
    ),
];

/// La nuit est-elle lancée, d'après les coups de chaud encore en cours ?
bool isNightOn(List<Boost> pBoosts, DateTime pNow) =>
    activeBoosts(pBoosts, pNow).values.any((pBoost) => pBoost.kind == BoostKind.night);

/// L'alerte de fin d'aération, une fois [pUntil] passé ; rien tant qu'aucune aération n'est lancée.
List<SensorAlert> airingAlerts(DateTime? pUntil, DateTime pNow) => [
  if (pUntil != null && !pNow.isBefore(pUntil))
    const SensorAlert(sensorName: 'Aération', kind: AlertKind.airing),
];

/// Réveil en douceur : la pièce de la clim [pHost] chauffe à [pTemp] pendant [wakeLead] avant
/// l'heure [pWake], puis encore une demi-heure, avant que le planning reprenne.
Boost wakeBoost(String pHost, DateTime pWake, double pTemp) => Boost(
  host: pHost,
  kind: BoostKind.wake,
  temp: pTemp,
  from: pWake.subtract(wakeLead),
  until: pWake.add(const Duration(minutes: 30)),
);
