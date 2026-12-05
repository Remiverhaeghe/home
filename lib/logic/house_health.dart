/// Coup d'œil sur l'état du relevé : combien de capteurs ont répondu récemment et la part des
/// lectures réussies aujourd'hui, pour répondre à « tout marche ? » avant le détail de chacun.
library;

import 'read_health.dart';

/// Un capteur qui a répondu dans ce délai compte comme vivant.
const aliveWithin = Duration(hours: 1);

enum HealthLevel { ok, warn, bad }

class HealthSummary {
  const HealthSummary({required this.total, required this.answering, this.todayRate});

  /// Capteurs suivis par le relevé en arrière-plan.
  final int total;

  /// Capteurs dont le dernier relevé réussi date de moins de [aliveWithin].
  final int answering;

  /// Part des tours réussis aujourd'hui, tous capteurs confondus ; null sans tour.
  final double? todayRate;

  /// Tous répondent : bon ; une partie : à surveiller ; aucun : mauvais.
  HealthLevel get level {
    if (total == 0 || answering == total) {
      return HealthLevel.ok;
    }

    return answering == 0 ? HealthLevel.bad : HealthLevel.warn;
  }
}

HealthSummary summarizeHealth(ReadHealth pHealth, DateTime pNow) {
  var vAnswering = 0;
  var vOk = 0;
  var vTotal = 0;
  for (final vSensor in pHealth.sensors.values) {
    final vLast = vSensor.lastOk;
    if (vLast != null && pNow.difference(vLast) < aliveWithin) {
      vAnswering++;
    }
    final vToday = vSensor.today(pNow);
    vOk += vToday.ok;
    vTotal += vToday.total;
  }

  return HealthSummary(
    total: pHealth.sensors.length,
    answering: vAnswering,
    todayRate: vTotal == 0 ? null : vOk / vTotal,
  );
}

/// Dernier envoi de nuit vers le PC trop ancien : plus d'un jour et demi, alors qu'il devrait
/// partir chaque nuit.
const nightlyStale = Duration(hours: 36);

bool nightlyIsStale(DateTime? pLastSent, DateTime pNow) =>
    pLastSent == null || pNow.difference(pLastSent) > nightlyStale;
