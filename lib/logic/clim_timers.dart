/// Programmations horaires d'une clim : à telle heure, certains jours, la mettre en marche dans un
/// mode (auto, chaud, froid, sec, ventilation) avec sa consigne, ou l'éteindre. Elles ne dépendent
/// d'aucune température : elles marchent même quand le téléphone est loin des capteurs. Une
/// programmation se rattrape jusqu'à [timerCatchUp] après son heure, puis est sautée pour la
/// journée (allumer le chauffage à 6 h 30 n'a plus de sens à 14 h).
library;

import 'dart:convert';

import 'daikin.dart';
import 'scene_schedule.dart';

/// Retard maximal toléré pour jouer une programmation.
const timerCatchUp = sceneCatchUp;

/// Bornes de la consigne d'une programmation, en °C.
const timerSetpointMin = 16.0;
const timerSetpointMax = 30.0;

/// Chaud, froid et automatique ont une consigne ; sec et ventilation n'en ont pas.
bool timerModeHasSetpoint(DaikinMode pMode) =>
    pMode == DaikinMode.auto || pMode == DaikinMode.cool || pMode == DaikinMode.heat;

class ClimTimer {
  const ClimTimer({
    required this.host,
    required this.weekdays,
    required this.minute,
    required this.on,
    this.mode,
    this.setpoint,
  });

  /// Adresse de la clim, comme dans les pièces du plan (`onecta:…` ou adresse du réseau).
  final String host;

  /// Jours de la semaine, 1 (lundi) à 7 (dimanche).
  final Set<int> weekdays;

  /// Heure de la commande, en minutes depuis minuit.
  final int minute;

  /// Marche (avec [mode] et [setpoint]) ou arrêt.
  final bool on;
  final DaikinMode? mode;
  final double? setpoint;

  /// Heure écrite « 06:30 ».
  String get timeLabel =>
      '${(minute ~/ 60).toString().padLeft(2, '0')}:${(minute % 60).toString().padLeft(2, '0')}';

  /// Clé de la dernière exécution : une programmation = clim, heure, action, mode.
  String get key => '$host|$minute|${on ? mode?.name ?? 'on' : 'off'}';

  /// La programmation telle qu'on la range : jours valides, heure dans la journée, aucune consigne
  /// pour un arrêt ou un mode sans consigne, consigne ramenée au demi-degré dans les bornes. Null
  /// sans clim ou sans jour.
  ClimTimer? normalized() {
    final vDays = {
      for (final vDay in weekdays)
        if (vDay >= 1 && vDay <= 7) vDay,
    };
    if (host.trim().isEmpty || vDays.isEmpty) {
      return null;
    }
    final vMode = on ? (mode ?? DaikinMode.heat) : null;
    final vSetpoint = on && vMode != null && timerModeHasSetpoint(vMode) && setpoint != null
        ? (setpoint!.clamp(timerSetpointMin, timerSetpointMax) * 2).round() / 2
        : null;

    return ClimTimer(
      host: host.trim(),
      weekdays: vDays,
      minute: minute.clamp(0, 24 * 60 - 1),
      on: on,
      mode: vMode,
      setpoint: vSetpoint,
    );
  }

  Map<String, Object?> toJson() => {
    'host': host,
    'weekdays': (weekdays.toList()..sort()),
    'minute': minute,
    'on': on,
    if (mode != null) 'mode': mode!.name,
    if (setpoint != null) 'setpoint': setpoint,
  };

  static ClimTimer? fromJson(Object? pJson) {
    if (pJson is! Map<String, dynamic>) {
      return null;
    }
    final vHost = pJson['host'];
    final vDays = pJson['weekdays'];
    final vMinute = pJson['minute'];
    final vOn = pJson['on'];
    if (vHost is! String || vDays is! List || vMinute is! int || vOn is! bool) {
      return null;
    }
    final vMode = DaikinMode.values.where((pMode) => pMode.name == pJson['mode']).firstOrNull;
    final vSetpoint = pJson['setpoint'];

    return ClimTimer(
      host: vHost,
      weekdays: {
        for (final vDay in vDays)
          if (vDay is int) vDay,
      },
      minute: vMinute,
      on: vOn,
      mode: vMode,
      setpoint: vSetpoint is num ? vSetpoint.toDouble() : null,
    ).normalized();
  }
}

/// Programmations rangées, lues sans planter : un contenu abîmé donne une liste vide, une entrée
/// invalide est écartée.
List<ClimTimer> parseClimTimers(String pText) {
  try {
    final vRoot = jsonDecode(pText);
    final vList = vRoot is Map<String, dynamic> ? vRoot['timers'] : null;
    if (vList is! List) {
      return [];
    }

    return [
      for (final vItem in vList)
        if (ClimTimer.fromJson(vItem) case final ClimTimer vTimer) vTimer,
    ];
  } on FormatException {
    return [];
  }
}

String climTimersJson(List<ClimTimer> pTimers) => jsonEncode({
  'version': 1,
  'timers': [for (final vTimer in pTimers) vTimer.toJson()],
});

String _dayKey(DateTime pAt) =>
    '${pAt.year.toString().padLeft(4, '0')}-${pAt.month.toString().padLeft(2, '0')}-'
    '${pAt.day.toString().padLeft(2, '0')}';

/// Programmations à jouer maintenant : le jour compte, l'heure est passée, le retard est toléré et
/// elles n'ont pas déjà été jouées aujourd'hui. [pLastRuns] donne, par clé, le jour de la dernière
/// exécution.
List<ClimTimer> dueTimers(List<ClimTimer> pTimers, DateTime pNow, Map<String, String> pLastRuns) {
  final vMinutes = pNow.hour * 60 + pNow.minute;

  return [
    for (final vTimer in pTimers)
      if (vTimer.weekdays.contains(pNow.weekday) &&
          vMinutes >= vTimer.minute &&
          vMinutes - vTimer.minute <= timerCatchUp.inMinutes &&
          pLastRuns[vTimer.key] != _dayKey(pNow))
        vTimer,
  ];
}

/// Dernières exécutions une fois la programmation jouée aujourd'hui ; les jours passés sont oubliés.
Map<String, String> markTimerRan(Map<String, String> pLastRuns, ClimTimer pTimer, DateTime pNow) =>
    {
      for (final vEntry in pLastRuns.entries)
        if (vEntry.value == _dayKey(pNow)) vEntry.key: vEntry.value,
      pTimer.key: _dayKey(pNow),
    };

/// Phrase pour l'historique des commandes : « programmation : marche en chaud à 21,0 °C ».
String timerWhy(ClimTimer pTimer) {
  if (!pTimer.on) {
    return 'programmation ${pTimer.timeLabel} : arrêt';
  }
  final vMode = switch (pTimer.mode ?? DaikinMode.heat) {
    DaikinMode.auto => 'auto',
    DaikinMode.heat => 'chaud',
    DaikinMode.cool => 'froid',
    DaikinMode.dry => 'sec',
    DaikinMode.fan => 'ventilation',
  };
  final vTarget = pTimer.setpoint == null
      ? ''
      : ' à ${pTimer.setpoint!.toStringAsFixed(1).replaceAll('.', ',')} °C';

  return 'programmation ${pTimer.timeLabel} : marche en $vMode$vTarget';
}

/// Programmations qui restent à jouer aujourd'hui après [pNow], dans l'ordre de l'heure : le jour
/// compte et l'heure n'est pas encore passée (elles n'ont donc pas pu être jouées).
List<ClimTimer> upcomingTimers(List<ClimTimer> pTimers, DateTime pNow) {
  final vNowMinute = pNow.hour * 60 + pNow.minute;
  final rNext = [
    for (final vTimer in pTimers)
      if (vTimer.weekdays.contains(pNow.weekday) && vTimer.minute > vNowMinute) vTimer,
  ]..sort((pA, pB) => pA.minute.compareTo(pB.minute));

  return rNext;
}
