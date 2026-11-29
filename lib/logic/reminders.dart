import 'dart:convert';

import 'alerts.dart';
import 'pellet_runs.dart';

/// Bornes de la périodicité d'un rappel, en jours.
const reminderDaysMin = 1;
const reminderDaysMax = 730;

/// Bornes d'un rappel selon les heures de marche du poêle.
const reminderHoursMin = 1;
const reminderHoursMax = 5000;

/// Un entretien qui revient : nettoyer les filtres d'une clim, changer une pile, purger un
/// radiateur. C'est Rémi qui donne le nom et la périodicité ; rien n'est supposé ici.
class Reminder {
  const Reminder({
    required this.name,
    required this.everyDays,
    required this.lastDone,
    this.everyHours,
  });

  /// Rappel selon l'usage : revient après [pHours] heures de marche du poêle.
  const Reminder.usage({required this.name, required int pHours, required this.lastDone})
    : everyDays = 0,
      everyHours = pHours;

  final String name;
  final int everyDays;

  /// Heures de marche du poêle entre deux entretiens ; null pour un rappel au calendrier.
  final int? everyHours;

  bool get byUsage => everyHours != null;

  /// Dernier entretien fait, ou jour de création du rappel.
  final DateTime lastDone;

  DateTime get dueOn => DateTime(lastDone.year, lastDone.month, lastDone.day + everyDays);

  /// Un rappel au calendrier est échu à sa date ; un rappel d'usage quand le poêle a marché
  /// [everyHours] heures depuis l'entretien, ce qui demande le journal de marche [pRuns] (sans lui,
  /// il n'est jamais échu).
  bool isDue(DateTime pNow, {PelletRuns? pRuns}) =>
      byUsage ? (hoursLeft(pRuns, pNow) ?? 1) <= 0 : !pNow.isBefore(dueOn);

  /// Heures de marche restantes avant l'entretien, négatives quand il est en retard ; null pour un
  /// rappel au calendrier ou sans journal de marche. Les heures du jour de l'entretien ne comptent
  /// pas : le journal range la marche par jour, pas par heure.
  double? hoursLeft(PelletRuns? pRuns, DateTime pNow) {
    if (!byUsage || pRuns == null) {
      return null;
    }
    final vNextDay = DateTime(lastDone.year, lastDone.month, lastDone.day + 1);

    return everyHours! - pRuns.hoursSince(vNextDay, pNow);
  }

  /// Jours restants avant l'échéance, négatif quand elle est dépassée.
  int daysLeft(DateTime pNow) => dueOn.difference(DateTime(pNow.year, pNow.month, pNow.day)).inDays;

  Reminder done(DateTime pNow) =>
      Reminder(name: name, everyDays: everyDays, lastDone: pNow, everyHours: everyHours);

  Map<String, Object> toJson() => {
    'nom': name,
    if (everyHours == null) 'jours': everyDays else 'heures': everyHours!,
    'fait': lastDone.toIso8601String(),
  };
}

/// Relit la liste ; un rappel abîmé est ignoré, les autres sont gardés.
List<Reminder> parseReminders(String pText) {
  final rReminders = <Reminder>[];
  try {
    for (final vItem in jsonDecode(pText) as List<dynamic>) {
      final vJson = vItem as Map<String, dynamic>;
      final vName = vJson['nom'];
      final vDays = vJson['jours'];
      final vHours = vJson['heures'];
      final vDone = DateTime.tryParse('${vJson['fait']}');
      if (vName is String && vName.trim().isNotEmpty && vDone != null) {
        if (vHours is int && vHours >= reminderHoursMin && vHours <= reminderHoursMax) {
          rReminders.add(Reminder.usage(name: vName, pHours: vHours, lastDone: vDone));
        } else if (vDays is int && vDays >= reminderDaysMin && vDays <= reminderDaysMax) {
          rReminders.add(Reminder(name: vName, everyDays: vDays, lastDone: vDone));
        }
      }
    }
  } on Object {
    return rReminders;
  }

  return rReminders;
}

String remindersJson(List<Reminder> pReminders) =>
    jsonEncode([for (final vReminder in pReminders) vReminder.toJson()]);

/// Les rappels échus, sous forme d'alertes : le nom du rappel tient lieu de capteur. [pRuns] est le
/// journal de marche du poêle, pour les rappels d'usage.
List<SensorAlert> dueReminderAlerts(
  List<Reminder> pReminders,
  DateTime pNow, {
  PelletRuns? pRuns,
}) => [
  for (final vReminder in pReminders)
    if (vReminder.isDue(pNow, pRuns: pRuns))
      SensorAlert(sensorName: vReminder.name, kind: AlertKind.maintenance),
];
