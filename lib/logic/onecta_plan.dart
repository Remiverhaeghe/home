/// Plan appliqué aux clims du cloud Daikin Onecta. Une clim du cloud est vue comme une clim locale
/// (réglages et température de pièce lue dans son journal de sonde), le plan décide comme pour
/// celles du réseau de la maison, puis la décision est ramenée en commandes Onecta.
library;

import 'automations.dart';
import 'boost.dart';
import 'daikin.dart';
import 'ac_units.dart';
import 'heating_costs.dart';
import 'house_calendar.dart';
import 'onecta.dart';
import 'plan.dart';
import 'probes.dart';
import 'reading.dart';
import 'vacation.dart';

/// Ce que le plan veut d'une clim du cloud.
class OnectaPlanAction {
  const OnectaPlanAction({
    required this.clim,
    required this.power,
    required this.mode,
    required this.setpoint,
    required this.reason,
    required this.lastRunKey,
    this.roomTemp,
    this.roomTempFromClim = false,
    this.roomTempSource,
    this.detail,
  });

  final OnectaClim clim;
  final bool power;
  final OnectaMode? mode;
  final double? setpoint;
  final PlanReason reason;
  final String lastRunKey;

  /// Température de pièce sur laquelle le plan a décidé ; null quand on ne la connaît pas.
  final double? roomTemp;

  /// Vrai quand la mesure vient de la sonde de la clim parce que le capteur relié était périmé.
  final bool roomTempFromClim;

  /// D'où vient la mesure : capteur relié, ou sonde de la clim avec l'écart retiré.
  final String? roomTempSource;

  /// Origine de la décision (planning, préchauffage, télétravail…), voir [PlanCommand.detail].
  final String? detail;

  /// Ce qui est noté dans l'historique des commandes : pourquoi le plan a agi.
  String get why => planWhyText(
    reason,
    roomTemp,
    setpoint,
    pFromClim: roomTempFromClim,
    pSource: roomTempSource,
    pDetail: detail,
  );
}

String _degrees(double pValue) => pValue.toStringAsFixed(1).replaceAll('.', ',');

/// Pourquoi le plan a envoyé une commande, en une phrase courte : la raison, la température de
/// pièce lue et la cible. Sert à comprendre après coup un réglage qu'on n'a pas fait soi-même.
String planWhyText(
  PlanReason pReason,
  double? pTemp,
  double? pTarget, {
  bool pFromClim = false,
  String? pSource,
  String? pDetail,
}) {
  final vLabel = switch (pReason) {
    PlanReason.windowOpen => 'fenêtre ouverte',
    PlanReason.vacation => 'mode vacances',
    PlanReason.comfort => 'confort',
    PlanReason.rule => 'règle',
    PlanReason.stove => 'poêle allumé',
  };
  final vFrom = pSource ?? (pFromClim ? 'sonde de la clim' : null);
  final vTemp = pTemp == null
      ? ''
      : ', pièce à ${_degrees(pTemp)} °C${vFrom == null ? '' : ' ($vFrom)'}';
  final vTarget = pTarget == null ? '' : ', cible ${_degrees(pTarget)} °C';
  final vMore = pDetail == null ? '' : ' ; $pDetail';

  return 'plan : $vLabel$vTemp$vTarget$vMore';
}

/// Adresse d'une clim du cloud dans les pièces du plan : c'est son identifiant de sonde.
String onectaHostOf(OnectaClim pClim) => onectaProbeId(pClim.key);

String _modeCode(OnectaMode? pMode) => switch (pMode) {
  OnectaMode.heating => '4',
  OnectaMode.cooling => '3',
  OnectaMode.dry => '2',
  OnectaMode.fanOnly => '6',
  _ => '0',
};

OnectaMode? _onectaMode(DaikinMode? pMode) => switch (pMode) {
  DaikinMode.heat => OnectaMode.heating,
  DaikinMode.cool => OnectaMode.cooling,
  DaikinMode.auto => OnectaMode.auto,
  _ => null,
};

/// Écart maximal entre la dernière lecture du cloud et l'instant du plan : le cloud n'est relu
/// qu'à l'ouverture de l'appli ou par le service d'arrière-plan.
const onectaPlanMaxAge = Duration(hours: 2, minutes: 30);

/// Décisions du plan pour les clims du cloud qui ont une pièce. Une clim hors ligne, sans mesure
/// de pièce ou sans pièce réglée n'est pas commandée.
List<OnectaPlanAction> evaluateOnectaPlan({
  required List<Room> pRooms,
  required List<OnectaClim> pClims,
  required ProbeLog pProbes,
  required DateTime pNow,
  VacationMode? pVacation,
  HouseCalendar? pCalendar,
  Map<String, DateTime> pLastRuns = const {},
  Map<String, Boost> pBoosts = const {},
  OffPeak? pOffPeak,
  bool pStoveRunning = false,
  double pStoveColdBelow = defaultStoveColdBelow,
  List<AutoRule> pRules = const [],
  List<Sensor> pSensors = const [],
  Map<String, String> pSensorLinks = const {},
  List<PlanSkip>? pSkips,
}) {
  final vHosts = {for (final vRoom in pRooms) vRoom.acHost};
  final vUnits = <AcUnit>[];
  final vSensors = <Sensor>[];
  final vControls = <String, DaikinControl>{};
  final vByHost = <String, OnectaClim>{};
  final vRoomTemps = <String, double>{};
  final vFromClim = <String>{};
  final vSources = <String, String>{};
  for (final vClim in pClims) {
    final vHost = onectaHostOf(vClim);
    final vLink = pSensorLinks[vClim.key];
    final vLinked = vLink == null
        ? null
        : pSensors.where((pSensor) => pSensor.name == vLink).firstOrNull;
    final vTemp = pProbes.lastOf(vHost);
    if (!vClim.online || !vHosts.contains(vHost) || (vTemp == null && vLinked?.last == null)) {
      continue;
    }
    vByHost[vHost] = vClim;
    // Le capteur choisi pour la clim passe avant la sonde propre de la clim, tant que sa mesure est
    // récente : téléphone loin des capteurs Bluetooth, la sonde de la clim, lue par le cloud, prend
    // le relais
    final vLinkedAge = vLinked?.last == null ? null : pNow.difference(vLinked!.last!.at);
    final vLinkedFresh =
        vLinkedAge != null && !vLinkedAge.isNegative && vLinkedAge <= onectaPlanMaxAge;
    final vProbeAge = vTemp == null ? null : pNow.difference(vTemp.at);
    final vProbeFresh = vProbeAge != null && !vProbeAge.isNegative && vProbeAge <= onectaPlanMaxAge;
    // Quand un capteur est relié, la sonde ne sert qu'une fois ramenée à la température de la pièce
    // par l'écart relevé entre les deux ; sans assez de mesures communes, elle ne sert pas.
    final vOffset = vLinked?.last == null
        ? 0.0
        : probeOffset(pProbes.of(vHost), [
            for (final vReading in vLinked!.readings)
              ProbeReading(at: vReading.at, temp: vReading.temp),
          ]);
    final vUseProbe =
        vTemp != null &&
        vOffset != null &&
        (vLinked?.last == null || (!vLinkedFresh && vProbeFresh));
    if (!vUseProbe && vLinked?.last == null) {
      pSkips?.add(
        PlanSkip(
          host: vHost,
          kind: 'sans-mesure',
          text: vTemp == null
              ? 'rien envoyé : aucune sonde de la clim ni capteur relié'
              : 'rien envoyé : sonde de la clim sans mesures communes avec un capteur relié '
                    '(écart non calculable)',
        ),
      );
      continue;
    }
    if (vUseProbe && vLinked?.last != null) {
      vFromClim.add(vHost);
    }
    final vShift = vUseProbe ? vOffset : 0.0;
    vSources[vHost] = !vUseProbe
        ? 'capteur ${vLinked!.name}'
        : vLinked?.last == null
        ? 'sonde de la clim'
        : 'sonde de la clim, écart de ${vShift.toStringAsFixed(1).replaceAll('.', ',')} °C retiré';
    vRoomTemps[vHost] = vUseProbe ? vTemp.temp - vShift : vLinked!.last!.temp;
    vUnits.add(
      AcUnit(name: vClim.name, host: vHost, sensorName: vUseProbe ? vHost : vLinked!.name),
    );
    vSensors.add(
      Sensor(
        name: vHost,
        readings: [
          for (final vReading in pProbes.of(vHost))
            Reading(at: vReading.at, temp: vReading.temp - vShift, humidity: 0),
        ],
      ),
    );
    vControls[vHost] = DaikinControl(
      power: vClim.on,
      modeCode: _modeCode(vClim.mode),
      setpoint: (vClim.setpoint ?? daikinDefaultSetpoint).toStringAsFixed(1),
      humidity: '0',
      fanRate: 'A',
      fanDirection: '0',
    );
  }
  // Le cloud ne donne pas l'humidité de la pièce : une règle d'humidité sur une clim du cloud ne
  // se déclenche jamais (sa mesure vaudrait 0 et ferait partir toute règle « sous »)
  final vRules = [
    for (final vRule in pRules)
      if (vByHost.containsKey(vRule.acHost) && vRule.metric == AutoMetric.temperature) vRule,
  ];
  final vResult = evaluatePlan(
    pRooms: pRooms,
    pRules: vRules,
    pVacation: pVacation,
    pCalendar: pCalendar,
    pUnits: vUnits,
    pSensors: [...vSensors, ...pSensors],
    pControls: vControls,
    pNow: pNow,
    pOutdoors: {
      for (final vEntry in vByHost.entries)
        if (vEntry.value.outdoorTemp != null) vEntry.key: vEntry.value.outdoorTemp!,
    },
    pLastRuns: pLastRuns,
    pStoveRunning: pStoveRunning,
    pStoveColdBelow: pStoveColdBelow,
    pBoosts: pBoosts,
    pOffPeak: pOffPeak,
    pMaxReadingAge: onectaPlanMaxAge,
    pSkips: pSkips,
  );

  return [
    for (final vCommand in vResult.commands)
      if (vByHost[vCommand.host] case final OnectaClim vClim)
        OnectaPlanAction(
          clim: vClim,
          power: vCommand.control.power,
          mode: vCommand.control.power
              ? _onectaMode(daikinModeOf(vCommand.control.modeCode))
              : null,
          setpoint: vCommand.control.power ? vCommand.control.setpointDegrees : null,
          reason: vCommand.reason,
          lastRunKey: vCommand.lastRunKey,
          roomTemp: vRoomTemps[vCommand.host],
          roomTempFromClim: vFromClim.contains(vCommand.host),
          roomTempSource: vSources[vCommand.host],
          detail: vCommand.detail,
        ),
  ];
}
