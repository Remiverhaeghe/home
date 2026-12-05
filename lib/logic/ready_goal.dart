/// Objectifs « pièce prête » : une pièce doit être à une température à une heure donnée, une fois ou
/// certains jours. La clim part avant l'heure, le temps que la pièce mette à monter d'après les
/// montées déjà mesurées ; sans mesure, une avance de départ.
library;

import 'dart:convert';

import 'boost.dart';
import 'heat_up.dart';
import 'reading.dart';

/// Temps pendant lequel la pièce reste à la température après l'heure choisie.
const goalHold = Duration(minutes: 60);

/// Avance prise tant que la pièce n'a pas de montée mesurée : un repère, pas une mesure.
const goalFallbackLead = Duration(minutes: 60);

String goalDayKey(DateTime pDay) =>
    '${pDay.year.toString().padLeft(4, '0')}-${pDay.month.toString().padLeft(2, '0')}-'
    '${pDay.day.toString().padLeft(2, '0')}';

class ReadyGoal {
  const ReadyGoal({
    required this.id,
    required this.host,
    required this.temp,
    required this.minute,
    this.weekdays = const {},
    this.date,
  });

  /// Identifiant propre à l'objectif, pour le retirer.
  final int id;

  /// Adresse de la clim de la pièce.
  final String host;

  /// Température voulue, en °C.
  final double temp;

  /// Heure voulue, en minutes depuis minuit.
  final int minute;

  /// Jours de la semaine concernés (1 lundi à 7 dimanche), pour un objectif qui se répète.
  final Set<int> weekdays;

  /// Jour (`aaaa-mm-jj`) d'un objectif qui ne sert qu'une fois ; null quand il se répète.
  final String? date;

  bool get once => date != null;

  bool appliesOn(DateTime pDay) =>
      once ? date == goalDayKey(pDay) : weekdays.contains(pDay.weekday);

  DateTime readyOn(DateTime pDay) => DateTime(pDay.year, pDay.month, pDay.day, 0, minute);

  /// Un objectif ponctuel dont l'heure et le maintien sont passés ne sert plus.
  bool isOver(DateTime pNow) {
    if (!once) {
      return false;
    }
    final vDay = DateTime.tryParse(date!);

    return vDay == null || !readyOn(vDay).add(goalHold).isAfter(pNow);
  }
}

/// Avance prise sur l'heure voulue : le temps de montée mesuré dans la pièce depuis sa température
/// actuelle, ou [goalFallbackLead] (avec `measured` à faux) quand la pièce n'a pas de montée mesurée.
({Duration lead, bool measured, int runs}) goalLead(ReadyGoal pGoal, List<Reading> pReadings) {
  if (pReadings.isNotEmpty) {
    final vEstimate = heatEstimate(
      pRuns: heatRuns(pReadings),
      pFrom: pReadings.last.temp,
      pTarget: pGoal.temp,
    );
    final vLead = vEstimate.lead;
    if (vLead != null) {
      return (lead: vLead, measured: true, runs: vEstimate.runs);
    }
  }

  return (lead: goalFallbackLead, measured: false, runs: 0);
}

/// Les objectifs en cours à l'instant [pNow], en coups de chaud : de l'heure de départ à la fin du
/// maintien. [pReadingsOf] donne les relevés de la pièce d'une clim, d'où vient le temps de montée.
List<Boost> goalBoosts({
  required List<ReadyGoal> pGoals,
  required List<Reading> Function(String pHost) pReadingsOf,
  required DateTime pNow,
}) {
  final rBoosts = <Boost>[];
  for (final vGoal in pGoals) {
    final vAdvance = goalLead(vGoal, pReadingsOf(vGoal.host)).lead;
    // La veille compte : un objectif tardif se maintient après minuit
    for (var vOffset = -1; vOffset <= 1; vOffset++) {
      final vDay = DateTime(pNow.year, pNow.month, pNow.day + vOffset);
      if (!vGoal.appliesOn(vDay)) {
        continue;
      }
      final vReady = vGoal.readyOn(vDay);
      final vStart = vReady.subtract(vAdvance);
      final vEnd = vReady.add(goalHold);
      if (!pNow.isBefore(vStart) && pNow.isBefore(vEnd)) {
        rBoosts.add(
          Boost(
            host: vGoal.host,
            kind: BoostKind.goal,
            temp: vGoal.temp,
            from: vStart,
            until: vEnd,
          ),
        );
        break;
      }
    }
  }

  return rBoosts;
}

String goalsToJson(List<ReadyGoal> pGoals) => jsonEncode([
  for (final vGoal in pGoals)
    {
      'id': vGoal.id,
      'host': vGoal.host,
      'temp': vGoal.temp,
      'minute': vGoal.minute,
      if (vGoal.weekdays.isNotEmpty) 'weekdays': vGoal.weekdays.toList()..sort(),
      if (vGoal.date != null) 'date': vGoal.date,
    },
]);

/// Lit les objectifs ; une entrée abîmée est ignorée.
List<ReadyGoal> parseGoals(String pText) {
  final Object? vRoot;
  try {
    vRoot = jsonDecode(pText);
  } on FormatException {
    return [];
  }
  if (vRoot is! List) {
    return [];
  }
  final rGoals = <ReadyGoal>[];
  for (final vItem in vRoot) {
    if (vItem is! Map<String, dynamic>) {
      continue;
    }
    final vId = vItem['id'];
    final vHost = vItem['host'];
    final vTemp = vItem['temp'];
    final vMinute = vItem['minute'];
    final vDays = vItem['weekdays'];
    final vDate = vItem['date'];
    final vWeekdays = vDays is List
        ? {
            for (final vDay in vDays)
              if (vDay is int && vDay >= 1 && vDay <= 7) vDay,
          }
        : <int>{};
    final vOnce = vDate is String && DateTime.tryParse(vDate) != null;
    if (vId is int &&
        vHost is String &&
        vHost.isNotEmpty &&
        vTemp is num &&
        vMinute is int &&
        vMinute >= 0 &&
        vMinute < 1440 &&
        (vOnce || vWeekdays.isNotEmpty)) {
      rGoals.add(
        ReadyGoal(
          id: vId,
          host: vHost,
          temp: vTemp.toDouble(),
          minute: vMinute,
          weekdays: vWeekdays,
          date: vOnce ? vDate : null,
        ),
      );
    }
  }

  return rGoals;
}
