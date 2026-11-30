/// Chronologie de la maison : les alertes, les commandes envoyées aux clims, au poêle et aux
/// relais, les changements d'étape du poêle et le rôle de l'appareil, sur une seule ligne de
/// temps. Les commandes viennent du journal détaillé, sous le sujet [eventTopic].
library;

import 'alert_history.dart';
import 'daikin.dart';
import 'journal_filter.dart';
import 'notes.dart';
import 'site_journal.dart';

/// Sujet du journal pour un événement de la maison (une commande qui a abouti).
const eventTopic = 'evenement';

/// Texte d'un changement de réglage de clim, ou null quand rien ne change : ce que l'on sait lire
/// dans les réglages envoyés (marche ou arrêt, mode, consigne).
String? acChangeText(DaikinControl? pBefore, DaikinControl pAfter) {
  final rParts = <String>[];
  if (pBefore == null || pBefore.power != pAfter.power) {
    rParts.add(pAfter.power ? 'marche' : 'arrêt');
  }
  final vMode = daikinModeOf(pAfter.modeCode);
  if (vMode != null && (pBefore == null || pBefore.modeCode != pAfter.modeCode)) {
    rParts.add('mode ${_modeName(vMode)}');
  }
  final vSetpoint = double.tryParse(pAfter.setpoint);
  if (vSetpoint != null && pBefore?.setpoint != pAfter.setpoint) {
    rParts.add('consigne ${vSetpoint.toStringAsFixed(1).replaceAll('.', ',')} °C');
  }

  return rParts.isEmpty ? null : rParts.join(', ');
}

String _modeName(DaikinMode pMode) => switch (pMode) {
  DaikinMode.auto => 'automatique',
  DaikinMode.dry => 'sec',
  DaikinMode.cool => 'froid',
  DaikinMode.heat => 'chaud',
  DaikinMode.fan => 'ventilation',
};

/// Sorte d'événement, pour les filtres.
enum TimelineKind { alert, command, stage, mode, site }

class TimelineEvent {
  const TimelineEvent({
    required this.at,
    required this.kind,
    required this.text,
    this.alert,
    this.site,
  });

  final DateTime at;
  final TimelineKind kind;

  /// Phrase du journal ; vide pour une alerte, que l'écran écrit d'après [alert].
  final String text;
  final AlertEntry? alert;

  /// Note de pièce ou début de séchage, que l'écran écrit d'après l'entrée.
  final SiteEntry? site;
}

/// Sorte d'événement d'une ligne du journal, null quand elle n'en est pas un (requêtes, essais,
/// relevés : le journal garde tout, la chronologie seulement ce qui change quelque chose).
TimelineKind? journalEventKind(JournalEntry pEntry) {
  if (pEntry.topic == eventTopic) {
    return TimelineKind.command;
  }
  if (pEntry.topic == 'poele' && pEntry.message.contains('étape')) {
    return TimelineKind.stage;
  }
  if (pEntry.topic == 'mode') {
    return TimelineKind.mode;
  }

  return null;
}

/// Alertes, événements du journal, notes de pièce et débuts de séchage, le plus récent d'abord.
List<TimelineEvent> houseTimeline({
  List<AlertEntry> alerts = const [],
  List<JournalEntry> journal = const [],
  List<HouseNote> notes = const [],
  Map<String, DateTime> drying = const {},
}) {
  final rEvents = <TimelineEvent>[
    for (final vAlert in alerts)
      TimelineEvent(at: vAlert.at, kind: TimelineKind.alert, text: '', alert: vAlert),
    for (final vEntry in journal)
      if (journalEventKind(vEntry) case final TimelineKind vKind)
        TimelineEvent(at: vEntry.at, kind: vKind, text: vEntry.message),
    for (final vEntry in buildSiteJournal(pNotes: notes, pDrying: drying))
      TimelineEvent(at: vEntry.at, kind: TimelineKind.site, text: '', site: vEntry),
  ]..sort((pA, pB) => pB.at.compareTo(pA.at));

  return rEvents;
}
