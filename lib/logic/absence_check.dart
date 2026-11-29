import 'vacation.dart';

/// Au-delà de ce nombre de jours, une absence est confirmée : c'est long pour une maison tenue
/// seulement hors gel.
const longAbsenceDays = 14;

/// Ce qu'il faut rappeler avant de lancer une absence.
enum AbsenceWarning { startsNow, long, stoveOn }

/// Les points à confirmer avant de lancer [pVacation] à l'instant [pNow]. Vide : rien à signaler.
List<AbsenceWarning> absenceWarnings(
  VacationMode pVacation,
  DateTime pNow, {
  required bool pStoveOn,
}) => [
  if (pVacation.isActiveAt(pNow)) AbsenceWarning.startsNow,
  if (pVacation.until.difference(pVacation.from).inDays > longAbsenceDays) AbsenceWarning.long,
  if (pStoveOn) AbsenceWarning.stoveOn,
];
