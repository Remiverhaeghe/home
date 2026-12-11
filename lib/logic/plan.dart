import 'dart:math';

import 'ac_units.dart';
import 'boost.dart';
import 'automations.dart';
import 'comfort.dart';
import 'daikin.dart';
import 'heating_start.dart';
import 'house_calendar.dart';
import 'heating_costs.dart';
import 'off_peak_preheat.dart';
import 'onecta_plan.dart';
import 'insights.dart';
import 'reading.dart';
import 'vacation.dart';

/// Une pièce suivie : sa clim, ses températures souhaitées et son planning.
class Room {
  const Room({required this.acHost, this.targets = const RoomTargets(), this.schedule = const []});

  final String acHost;
  final RoomTargets targets;
  final List<ScheduleSlot> schedule;
}

/// Pourquoi une commande est envoyée.
enum PlanReason { windowOpen, vacation, comfort, rule, stove }

/// Une commande à envoyer à la clim [host].
class PlanCommand {
  const PlanCommand({
    required this.host,
    required this.control,
    required this.reason,
    this.key,
    this.detail,
    this.roomTemp,
    this.sensorName,
  });

  final String host;
  final DaikinControl control;
  final PlanReason reason;

  /// D'où vient la décision, pour le journal : origine du profil (planning, préchauffage,
  /// télétravail, repos), coup de chaud, absence, poêle ou règle.
  final String? detail;

  /// Température de pièce sur laquelle la décision a été prise, et capteur qui l'a mesurée.
  final double? roomTemp;
  final String? sensorName;

  /// Clé du délai entre deux commandes, la règle pour une règle, la clim sinon.
  final String? key;

  String get lastRunKey => key ?? '$host|${reason.name}';
}

/// Commandes décidées et clims où une fenêtre ouverte vient d'être détectée.
/// Une raison pour laquelle le plan n'a rien envoyé à une clim, pour le journal détaillé. Le
/// [kind] sert à n'écrire la ligne que lorsque le motif change.
class PlanSkip {
  const PlanSkip({required this.host, required this.kind, required this.text});

  final String host;
  final String kind;
  final String text;
}

class PlanResult {
  const PlanResult({required this.commands, required this.windowHosts});

  final List<PlanCommand> commands;
  final Set<String> windowHosts;
}

/// Une chute de [windowDrop] °C ou plus en [windowSpan] veut dire fenêtre ouverte ; la clim reste
/// alors au repos pendant [windowHold].
const windowDrop = 1.5;
const windowSpan = Duration(minutes: 10);
const windowHold = Duration(minutes: 30);

/// Quand le poêle marche, la clim ne chauffe pas en plus tant que la pièce est à cette température
/// ou plus. En dessous, il fait trop froid : les deux peuvent tourner ensemble.
const defaultStoveColdBelow = 16.0;

/// Délais minimaux entre deux commandes de même nature sur une clim.
const comfortGap = Duration(minutes: 10);
const frostGap = Duration(minutes: 30);

/// Vrai quand le capteur a perdu [windowDrop] °C ou plus pendant les [windowSpan] qui précèdent
/// [pNow], jusqu'à son dernier relevé.
bool windowOpened(Sensor pSensor, DateTime pNow) {
  final vLast = pSensor.last;
  if (vLast == null) {
    return false;
  }
  final vSince = pNow.subtract(windowSpan);
  final vRecent = pSensor.readings
      .where((pReading) => !pReading.at.isBefore(vSince) && !pReading.at.isAfter(pNow))
      .toList();
  if (vRecent.length < 2 || !vRecent.contains(vLast)) {
    return false;
  }
  final vHighest = vRecent.map((pReading) => pReading.temp).reduce(max);

  return vHighest - vLast.temp >= windowDrop;
}

String _hm(DateTime pAt) =>
    '${pAt.hour.toString().padLeft(2, '0')}:${pAt.minute.toString().padLeft(2, '0')}';

String _dm(DateTime pAt) =>
    '${pAt.day.toString().padLeft(2, '0')}/${pAt.month.toString().padLeft(2, '0')}';

String _span(Duration pSpan) {
  final vMinutes = pSpan.inMinutes;

  if (vMinutes < 60) {
    return '$vMinutes min';
  }

  return '${vMinutes ~/ 60} h ${(vMinutes % 60).toString().padLeft(2, '0')}';
}

String _profileName(ProfileKind pProfile) => switch (pProfile) {
  ProfileKind.comfort => 'confort',
  ProfileKind.night => 'nuit',
  ProfileKind.eco => 'éco',
  ProfileKind.away => 'absent',
};

/// Jour lu dans le planning : normal, télétravail (avec ou sans plages dédiées) ou repos.
String _dayText(Room pRoom, DateTime pNow, HouseCalendar? pCalendar) {
  final vKind = pCalendar?.kindOf(pNow) ?? DayKind.normal;

  return switch (vKind) {
    DayKind.normal => 'jour normal',
    DayKind.rest => 'jour de repos',
    DayKind.remote =>
      pRoom.schedule.any((pSlot) => pSlot.weekdays.contains(remoteDayKey))
          ? 'jour de télétravail'
          : 'jour de télétravail sans plages dédiées, planning du jour normal',
  };
}

/// Profil de la pièce à l'instant [pNow] et sa provenance, avancé au confort quand l'heure de
/// chauffe mesurée pour la prochaine plage de confort est passée : la pièce est alors chaude au
/// début de la plage.
({ProfileKind profile, String origin}) _profileWithLead(
  Room pRoom,
  Sensor pSensor,
  double pTemp,
  DateTime pNow,
  HouseCalendar? pCalendar,
  OffPeak? pOffPeak,
) {
  final vProfile = profileAt(pRoom.schedule, pNow, pCalendar: pCalendar);
  final vPlanned = (
    profile: vProfile,
    origin: 'planning ${_profileName(vProfile)}, ${_dayText(pRoom, pNow, pCalendar)}',
  );
  if (vProfile == ProfileKind.comfort) {
    return vPlanned;
  }
  final vStart = heatingStart(
    pRoom: pRoom,
    pTime: heatingTime(pSensor.readings),
    pNow: pNow,
    pCalendar: pCalendar,
    pCurrentTemp: pTemp,
  );

  if (vStart == null) {
    return vPlanned;
  }
  final vAt = pOffPeak?.preheatStart(vStart.startAt, vStart.lead) ?? vStart.startAt;
  if (pNow.isBefore(vAt)) {
    return vPlanned;
  }

  return (
    profile: ProfileKind.comfort,
    origin:
        'préchauffage : plage de confort à ${_hm(vStart.slotAt)}, départ à ${_hm(vAt)}, '
        'anticipation ${_span(vStart.slotAt.difference(vAt))} '
        '(durée de chauffe mesurée ${_span(vStart.lead)}), '
        'planning ${_profileName(vProfile)}, ${_dayText(pRoom, pNow, pCalendar)}',
  );
}

bool _gapPassed(Map<String, DateTime> pLastRuns, String pKey, Duration pGap, DateTime pNow) {
  final vLast = pLastRuns[pKey];

  return vLast == null || pNow.difference(vLast) >= pGap;
}

/// Ce qui doit tourner à l'instant [pNow], clim par clim : fenêtre ouverte, puis absence (hors gel
/// ou remontée avant le retour), puis température souhaitée du planning, puis règles de seuil
/// pour les clims restées sans commande. Une clim n'est commandée que si son capteur est relié et
/// récent et si son état est connu. [pOutdoors] donne la température dehors par adresse de clim.
PlanResult evaluatePlan({
  required List<Room> pRooms,
  required List<AutoRule> pRules,
  required VacationMode? pVacation,
  HouseCalendar? pCalendar,
  required List<AcUnit> pUnits,
  required List<Sensor> pSensors,
  required Map<String, DaikinControl> pControls,
  required DateTime pNow,
  Map<String, double> pOutdoors = const {},
  Map<String, DateTime> pLastRuns = const {},
  Map<String, DateTime> pWindowSince = const {},
  bool pStoveRunning = false,
  double pStoveColdBelow = defaultStoveColdBelow,
  Map<String, Boost> pBoosts = const {},
  OffPeak? pOffPeak,
  Duration pMaxReadingAge = maxReadingAge,
  List<PlanSkip>? pSkips,
}) {
  final vCommands = <PlanCommand>[];
  final vWindowHosts = <String>{};
  final vHandled = <String>{};
  final vActive = pVacation != null && pVacation.isActiveAt(pNow) ? pVacation : null;
  final vPreheating = vActive?.isPreheatingAt(pNow) ?? false;

  for (final vUnit in pUnits) {
    final vHost = vUnit.host;
    final vControl = pControls[vHost];
    final vSensor = pSensors.where((pSensor) => pSensor.name == vUnit.sensorName).firstOrNull;
    final vReading = vSensor?.last;
    if (vSensor == null || vControl == null || vReading == null) {
      pSkips?.add(
        PlanSkip(
          host: vHost,
          kind: 'sans-mesure',
          text: vSensor == null
              ? 'rien envoyé : capteur « ${vUnit.sensorName ?? 'aucun'} » introuvable'
              : vControl == null
              ? 'rien envoyé : état de la clim inconnu'
              : 'rien envoyé : le capteur ${vSensor.name} n\'a aucun relevé',
        ),
      );
      continue;
    }
    final vAge = pNow.difference(vReading.at);
    if (vAge > pMaxReadingAge || vAge.isNegative) {
      pSkips?.add(
        PlanSkip(
          host: vHost,
          kind: 'mesure-perimee',
          text:
              'rien envoyé : mesure de ${vSensor.name} vieille de ${_span(vAge)} '
              '(limite ${_span(pMaxReadingAge)})',
        ),
      );
      continue;
    }
    final vSince = pWindowSince[vHost];
    final vHeld = vSince != null && pNow.difference(vSince) < windowHold;
    final vDetected = !vHeld && windowOpened(vSensor, pNow);
    if (vHeld || vDetected) {
      vHandled.add(vHost);
      if (vDetected) {
        vWindowHosts.add(vHost);
        if (vControl.power) {
          vCommands.add(
            PlanCommand(
              host: vHost,
              control: vControl.copyWith(power: false),
              reason: PlanReason.windowOpen,
              detail:
                  'chute de ${windowDrop.toStringAsFixed(1).replaceAll('.', ',')} °C ou plus '
                  'en ${windowSpan.inMinutes} min, repos ${windowHold.inMinutes} min',
              roomTemp: vReading.temp,
              sensorName: vSensor.name,
            ),
          );
        }
      } else {
        final vLeft = windowHold - pNow.difference(vSince!);
        pSkips?.add(
          PlanSkip(
            host: vHost,
            kind: 'fenetre',
            text: 'rien envoyé : fenêtre ouverte, clim au repos encore ${_span(vLeft)}',
          ),
        );
      }
      continue;
    }
    DaikinControl? vTarget;
    double? vWantedTemp;
    PlanReason? vReason;
    String? vDetail;
    var vGap = comfortGap;
    if (vActive != null && !vPreheating) {
      vTarget = frostControl(vActive, vReading.temp, vControl);
      vReason = PlanReason.vacation;
      vDetail = 'absence jusqu\'au ${_dm(vActive.until)} ${_hm(vActive.until)}, hors gel';
      vGap = frostGap;
    } else {
      final vRoom = pRooms.where((pRoom) => pRoom.acHost == vHost).firstOrNull;
      final vBoost = pBoosts[vHost];
      if (vRoom != null || (vBoost != null && vBoost.isActiveAt(pNow))) {
        // Un coup de chaud en cours (douche, bain, lessive) remplace la température du planning
        final vLead = vPreheating || vRoom == null
            ? null
            : _profileWithLead(vRoom, vSensor, vReading.temp, pNow, pCalendar, pOffPeak);
        final vProfile = vLead?.profile ?? ProfileKind.comfort;
        final vBoosted = vBoost != null && vBoost.isActiveAt(pNow);
        final vWanted = vBoosted
            ? vBoost.temp
            : (vRoom?.targets ?? const RoomTargets()).of(vProfile);
        vWantedTemp = vWanted;
        vDetail = vBoosted
            ? 'coup de chaud (${vBoost.kind.name}) jusqu\'à ${_hm(vBoost.until)}, '
                  '${vLead?.origin ?? 'sans pièce au planning'}'
            : vPreheating
            ? 'remontée avant le retour de vacances'
            : vLead?.origin;
        vTarget = comfortControl(
          pTarget: vWanted,
          pTemp: vReading.temp,
          pControl: vControl,
          pOutdoor: pOutdoors[vHost],
        );
        vReason = PlanReason.comfort;
      } else {
        pSkips?.add(
          PlanSkip(
            host: vHost,
            kind: 'hors-plan',
            text: 'rien envoyé : la clim n\'a pas de pièce dans le plan',
          ),
        );
      }
    }
    if (vReason == PlanReason.comfort && pStoveRunning && vReading.temp >= pStoveColdBelow) {
      // Le poêle chauffe déjà : la clim ne chauffe pas en plus, et s'arrête si elle chauffait
      final vHeating = vControl.power && vControl.mode == DaikinMode.heat;
      if (vTarget != null && vTarget.power && vTarget.mode == DaikinMode.heat) {
        vTarget = vHeating ? vControl.copyWith(power: false) : null;
        vReason = PlanReason.stove;
        vDetail =
            'poêle en marche, pièce à ${vReading.temp.toStringAsFixed(1)} °C ou plus '
            'de ${pStoveColdBelow.toStringAsFixed(1)} °C, la clim ne chauffe pas en plus';
      } else if (vTarget == null && vHeating) {
        vTarget = vControl.copyWith(power: false);
        vReason = PlanReason.stove;
        vDetail = 'poêle en marche, la clim qui chauffait s\'arrête';
      }
    }
    if (vReason == PlanReason.comfort && pStoveRunning) {
      // Le poêle explique la chaleur de la pièce : pas de froid, et la clim qui refroidissait s'arrête
      final vCooling = vControl.power && vControl.mode == DaikinMode.cool;
      if (vTarget != null && vTarget.power && vTarget.mode == DaikinMode.cool) {
        vTarget = vCooling ? vControl.copyWith(power: false) : null;
        vReason = PlanReason.stove;
        vDetail = 'poêle en marche, pas de froid en plus';
      } else if (vTarget == null && vCooling) {
        vTarget = vControl.copyWith(power: false);
        vReason = PlanReason.stove;
        vDetail = 'poêle en marche, la clim qui refroidissait s\'arrête';
      }
    }
    if (vTarget != null && vReason != null) {
      final vCommand = PlanCommand(
        host: vHost,
        control: vTarget,
        reason: vReason,
        detail: vDetail,
        roomTemp: vReading.temp,
        sensorName: vSensor.name,
      );
      if (_gapPassed(pLastRuns, vCommand.lastRunKey, vGap, pNow)) {
        vCommands.add(vCommand);
        vHandled.add(vHost);
      } else {
        pSkips?.add(
          PlanSkip(
            host: vHost,
            kind: 'ecart',
            text:
                '${planWhyText(vReason, vReading.temp, vTarget.power ? vTarget.setpointDegrees : null, pDetail: vDetail)} '
                ': commande retenue, écart minimal de ${_span(vGap)} pas encore passé',
          ),
        );
      }
    } else if (vReason != null) {
      final vWhy = vReason == PlanReason.vacation
          ? 'absence, hors gel'
          : 'cible ${vWantedTemp == null ? '?' : vWantedTemp.toStringAsFixed(1).replaceAll('.', ',')} °C';
      pSkips?.add(
        PlanSkip(
          host: vHost,
          kind: 'au-point',
          text:
              'rien à faire : pièce à ${vReading.temp.toStringAsFixed(1).replaceAll('.', ',')} °C '
              '(capteur ${vSensor.name}), $vWhy'
              '${vDetail == null ? '' : ' ; $vDetail'}',
        ),
      );
    }
  }

  if (vActive == null) {
    for (final vDecision in evaluateRules(
      pRules: pRules,
      pUnits: pUnits,
      pSensors: pSensors,
      pControls: pControls,
      pNow: pNow,
      pLastRuns: pLastRuns,
      pStoveOn: pStoveRunning,
    )) {
      final vHost = vDecision.rule.acHost;
      if (vHandled.add(vHost)) {
        vCommands.add(
          PlanCommand(
            host: vHost,
            control: vDecision.control,
            reason: PlanReason.rule,
            key: vDecision.rule.key,
            detail:
                'règle « ${vDecision.rule.name} » : '
                '${vDecision.rule.metric == AutoMetric.humidity ? 'humidité' : 'température'} '
                '${vDecision.rule.side == AutoSide.above ? 'au-dessus' : 'sous'} '
                '${vDecision.rule.threshold.toStringAsFixed(1).replaceAll('.', ',')}',
          ),
        );
      }
    }
  }

  return PlanResult(commands: vCommands, windowHosts: vWindowHosts);
}
