/// Premier lancement : rappels d'entretien proposés. Home ne suppose aucune périodicité : chaque
/// rappel démarre sur « Aucun » et c'est l'utilisateur qui choisit.
library;

import 'reminders.dart';

/// Entretiens courants proposés ; leurs noms sont repris tels quels par les rappels.
const maintenanceSuggestions = [
  'Nettoyer les filtres des climatisations',
  'Nettoyer le poêle à pellets',
  'Changer les piles des capteurs',
];

/// Périodicités au choix, en jours ; 0 pour aucun rappel.
const maintenancePeriods = [0, 30, 90, 180, 365];

/// Rappels créés à partir des choix : [pChosen] associe un nom à sa périodicité ; ceux à 0 jour ou
/// hors bornes sont ignorés. Le jour de départ est [pNow].
List<Reminder> remindersFromChoices(Map<String, int> pChosen, DateTime pNow) => [
  for (final vEntry in pChosen.entries)
    if (vEntry.value >= reminderDaysMin && vEntry.value <= reminderDaysMax)
      Reminder(name: vEntry.key, everyDays: vEntry.value, lastDone: pNow),
];
