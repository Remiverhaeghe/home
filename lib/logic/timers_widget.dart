/// Contenu de `programmations-widget.json` : les prochaines programmations de clim, pour le widget
/// d'écran d'accueil. Le service d'arrière-plan l'écrit, le widget natif ne fait que le lire.
library;

import 'dart:convert';

import 'clim_timers.dart';
import 'units.dart';

/// Nombre de lignes montrées par le widget.
const timersWidgetLines = 5;

/// Les programmations qui restent aujourd'hui, ou celles de demain quand la journée est finie. Vide
/// sans programmation.
({bool tomorrow, List<ClimTimer> timers}) nextTimers(List<ClimTimer> pTimers, DateTime pNow) {
  final vToday = upcomingTimers(pTimers, pNow);
  if (vToday.isNotEmpty) {
    return (tomorrow: false, timers: vToday);
  }
  final vTomorrow = DateTime(pNow.year, pNow.month, pNow.day + 1);
  final vAll = [
    for (final vTimer in pTimers)
      if (vTimer.weekdays.contains(vTomorrow.weekday)) vTimer,
  ]..sort((pA, pB) => pA.minute.compareTo(pB.minute));

  return (tomorrow: true, timers: vAll);
}

/// JSON du widget : `{"demain": bool, "lignes": [{"heure", "clim", "action"}]}` ; null sans
/// programmation à venir, pour que le widget le dise.
String? timersWidgetJson({
  required List<ClimTimer> pTimers,
  required Map<String, String> pNames,
  required DateTime pNow,
  required Units pUnits,
}) {
  final vNext = nextTimers(pTimers, pNow);
  if (vNext.timers.isEmpty) {
    return null;
  }

  return jsonEncode({
    'demain': vNext.tomorrow,
    'lignes': [
      for (final vTimer in vNext.timers.take(timersWidgetLines))
        {
          'heure': pUnits.time(DateTime(2000, 1, 1, vTimer.minute ~/ 60, vTimer.minute % 60)),
          'clim': pNames[vTimer.host] ?? vTimer.host,
          'action': !vTimer.on
              ? 'Arrêt'
              : vTimer.setpoint == null
              ? 'Marche'
              : 'Marche ${pUnits.temp(vTimer.setpoint!)}',
        },
    ],
  });
}
