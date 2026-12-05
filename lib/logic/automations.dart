import 'dart:convert';

import 'ac_units.dart';
import 'daikin.dart';
import 'reading.dart';

/// Mesure du capteur surveillée par une règle.
enum AutoMetric { humidity, temperature }

/// Sens du dépassement : au-dessus ou au-dessous du seuil.
enum AutoSide { above, below }

/// Ce que fait la règle sur la climatisation. Le mode sec n'est pas commandé par Home.
enum AutoActionKind { powerOff, cool, heat, auto }

/// Délai minimal entre deux déclenchements d'une même règle, pour ne pas lutter contre quelqu'un
/// qui règle la clim à la main.
const defaultMinGap = Duration(minutes: 30);

/// Au-delà, le dernier relevé du capteur est jugé trop vieux pour décider.
const maxReadingAge = Duration(minutes: 20);

/// Ce qu'une condition supplémentaire regarde : la mesure d'un autre capteur, ou le poêle.
enum AutoConditionKind { sensor, stoveOn, stoveOff }

/// Condition en plus du capteur de la clim : toutes celles d'une règle doivent tenir (« et »).
class AutoCondition {
  const AutoCondition.sensor({
    required String this.sensorName,
    required AutoMetric this.metric,
    required AutoSide this.side,
    required double this.threshold,
  }) : kind = AutoConditionKind.sensor;

  const AutoCondition.stove({required bool pOn})
    : kind = pOn ? AutoConditionKind.stoveOn : AutoConditionKind.stoveOff,
      sensorName = null,
      metric = null,
      side = null,
      threshold = null;

  final AutoConditionKind kind;
  final String? sensorName;
  final AutoMetric? metric;
  final AutoSide? side;
  final double? threshold;

  /// Vrai quand la condition tient. Faux sans relevé récent du capteur, ou sans état du poêle :
  /// dans le doute, la règle ne déclenche rien.
  bool holds({required List<Sensor> pSensors, required bool? pStoveOn, required DateTime pNow}) {
    if (kind != AutoConditionKind.sensor) {
      return pStoveOn != null && pStoveOn == (kind == AutoConditionKind.stoveOn);
    }
    final vReading = pSensors.where((pSensor) => pSensor.name == sensorName).firstOrNull?.last;
    if (vReading == null) {
      return false;
    }
    final vAge = pNow.difference(vReading.at);
    if (vAge > maxReadingAge || vAge.isNegative) {
      return false;
    }
    final vValue = metric == AutoMetric.humidity ? vReading.humidity : vReading.temp;

    return side == AutoSide.above ? vValue > threshold! : vValue < threshold!;
  }
}

/// Une règle : quand la mesure du capteur de la pièce passe le seuil, la clim reçoit l'action.
class AutoRule {
  const AutoRule({
    required this.name,
    required this.acHost,
    required this.metric,
    required this.side,
    required this.threshold,
    required this.action,
    this.setpoint,
    this.minGap = defaultMinGap,
    this.conditions = const [],
    this.anyCondition = false,
  });

  final String name;

  /// Adresse de la climatisation, la même que dans [AcUnit.host].
  final String acHost;
  final AutoMetric metric;
  final AutoSide side;
  final double threshold;
  final AutoActionKind action;

  /// Consigne en °C pour le froid, le chaud et l'automatique. Sans valeur, celle de l'appareil.
  final double? setpoint;
  final Duration minGap;

  /// Conditions en plus du seuil du capteur de la clim, toutes à remplir.
  final List<AutoCondition> conditions;

  /// Vrai quand une seule des [conditions] suffit (« ou »), faux quand il les faut toutes (« et »).
  /// Le seuil du capteur de la clim reste toujours à remplir.
  final bool anyCondition;

  /// Clé qui range le dernier déclenchement de la règle.
  String get key => '$acHost|$name';

  /// Vrai quand la mesure [pReading] est du mauvais côté du seuil.
  bool isMet(Reading pReading) {
    final vValue = metric == AutoMetric.humidity ? pReading.humidity : pReading.temp;

    return side == AutoSide.above ? vValue > threshold : vValue < threshold;
  }

  /// Vrai quand les conditions en plus sont remplies : toutes, ou une seule avec [anyCondition].
  /// Sans condition, rien n'est exigé.
  bool conditionsHold({
    required List<Sensor> pSensors,
    required bool? pStoveOn,
    required DateTime pNow,
  }) {
    bool holds(AutoCondition pCondition) =>
        pCondition.holds(pSensors: pSensors, pStoveOn: pStoveOn, pNow: pNow);

    return conditions.isEmpty || (anyCondition ? conditions.any(holds) : conditions.every(holds));
  }

  /// Réglages à envoyer pour appliquer l'action, null quand l'appareil est déjà dans cet état.
  DaikinControl? targetFor(DaikinControl pCurrent) {
    DaikinControl? vTarget;
    if (action == AutoActionKind.powerOff) {
      vTarget = pCurrent.power ? pCurrent.copyWith(power: false) : null;
    } else {
      final vMode = switch (action) {
        AutoActionKind.cool => DaikinMode.cool,
        AutoActionKind.heat => DaikinMode.heat,
        _ => DaikinMode.auto,
      };
      final vWithMode = pCurrent.withMode(vMode)?.copyWith(power: true);
      final vDegrees = setpoint;
      vTarget = vDegrees == null ? vWithMode : (vWithMode?.withSetpoint(vDegrees) ?? vWithMode);
    }
    if (vTarget == null || vTarget.toQuery() == pCurrent.toQuery()) {
      return null;
    }

    return vTarget;
  }
}

/// Une commande décidée : la règle qui la déclenche et les réglages à envoyer.
class AutoDecision {
  const AutoDecision({required this.rule, required this.control});

  final AutoRule rule;
  final DaikinControl control;
}

/// Règles à déclencher à l'instant [pNow]. Une règle est ignorée quand sa clim n'est pas reliée à un
/// capteur, quand le capteur n'a pas de relevé récent, quand l'état de la clim est inconnu, quand
/// elle a déjà tourné depuis moins de [AutoRule.minGap], quand une condition en plus ne tient pas
/// ou quand la clim est déjà réglée ainsi. [pStoveOn] est l'état du poêle, null s'il est inconnu.
List<AutoDecision> evaluateRules({
  required List<AutoRule> pRules,
  required List<AcUnit> pUnits,
  required List<Sensor> pSensors,
  required Map<String, DaikinControl> pControls,
  required DateTime pNow,
  Map<String, DateTime> pLastRuns = const {},
  bool? pStoveOn,
}) {
  final rDecisions = <AutoDecision>[];
  for (final vRule in pRules) {
    final vUnit = pUnits.where((pUnit) => pUnit.host == vRule.acHost).firstOrNull;
    final vSensorName = vUnit?.sensorName;
    final vControl = pControls[vRule.acHost];
    if (vSensorName == null || vControl == null) {
      continue;
    }
    final vReading = pSensors.where((pSensor) => pSensor.name == vSensorName).firstOrNull?.last;
    if (vReading == null) {
      continue;
    }
    final vAge = pNow.difference(vReading.at);
    if (vAge > maxReadingAge || vAge.isNegative) {
      continue;
    }
    final vLast = pLastRuns[vRule.key];
    if (vLast != null && pNow.difference(vLast) < vRule.minGap) {
      continue;
    }
    if (!vRule.isMet(vReading)) {
      continue;
    }
    if (!vRule.conditionsHold(pSensors: pSensors, pStoveOn: pStoveOn, pNow: pNow)) {
      continue;
    }
    final vTarget = vRule.targetFor(vControl);
    if (vTarget != null) {
      rDecisions.add(AutoDecision(rule: vRule, control: vTarget));
    }
  }

  return rDecisions;
}

/// Version du fichier `automatismes.json`.
const autoRulesVersion = 1;

/// Fichier des règles. Une règle incomplète ou au seuil absurde est ignorée.
List<AutoRule> parseAutoRules(String pJson) {
  final Object? vRoot;
  try {
    vRoot = jsonDecode(pJson);
  } on FormatException {
    return [];
  }
  if (vRoot is! Map<String, dynamic> || vRoot['version'] != autoRulesVersion) {
    return [];
  }
  final vList = vRoot['rules'];
  final rRules = <AutoRule>[];
  if (vList is List) {
    for (final vEntry in vList) {
      final vRule = vEntry is Map<String, dynamic> ? _parseRule(vEntry) : null;
      if (vRule != null) {
        rRules.add(vRule);
      }
    }
  }

  return rRules;
}

AutoRule? _parseRule(Map<String, dynamic> pEntry) {
  final vName = pEntry['name'];
  final vHost = pEntry['ac'];
  final vThreshold = pEntry['threshold'];
  final vMetric = AutoMetric.values.asNameMap()[pEntry['metric']];
  final vSide = AutoSide.values.asNameMap()[pEntry['side']];
  final vAction = AutoActionKind.values.asNameMap()[pEntry['action']];
  if (vName is! String ||
      vName.trim().isEmpty ||
      vHost is! String ||
      vHost.isEmpty ||
      vThreshold is! num ||
      vMetric == null ||
      vSide == null ||
      vAction == null) {
    return null;
  }
  final vSetpoint = pEntry['setpoint'];
  final vGap = pEntry['minGapMinutes'];

  return AutoRule(
    name: vName,
    acHost: vHost,
    metric: vMetric,
    side: vSide,
    threshold: vThreshold.toDouble(),
    action: vAction,
    setpoint: vSetpoint is num ? vSetpoint.toDouble() : null,
    minGap: vGap is int && vGap >= 0 ? Duration(minutes: vGap) : defaultMinGap,
    conditions: _parseConditions(pEntry['conditions']),
    anyCondition: pEntry['anyCondition'] == true,
  );
}

List<AutoCondition> _parseConditions(Object? pRaw) {
  final rConditions = <AutoCondition>[];
  if (pRaw is! List) {
    return rConditions;
  }
  for (final vEntry in pRaw) {
    if (vEntry is! Map<String, dynamic>) {
      continue;
    }
    final vKind = vEntry['kind'];
    if (vKind == 'stoveOn' || vKind == 'stoveOff') {
      rConditions.add(AutoCondition.stove(pOn: vKind == 'stoveOn'));
      continue;
    }
    final vSensor = vEntry['sensor'];
    final vThreshold = vEntry['threshold'];
    final vMetric = AutoMetric.values.asNameMap()[vEntry['metric']];
    final vSide = AutoSide.values.asNameMap()[vEntry['side']];
    if (vKind == 'sensor' &&
        vSensor is String &&
        vSensor.isNotEmpty &&
        vThreshold is num &&
        vMetric != null &&
        vSide != null) {
      rConditions.add(
        AutoCondition.sensor(
          sensorName: vSensor,
          metric: vMetric,
          side: vSide,
          threshold: vThreshold.toDouble(),
        ),
      );
    }
  }

  return rConditions;
}

String autoRulesJson(List<AutoRule> pRules) => const JsonEncoder.withIndent('  ').convert({
  'version': autoRulesVersion,
  'rules': [
    for (final vRule in pRules)
      {
        'name': vRule.name,
        'ac': vRule.acHost,
        'metric': vRule.metric.name,
        'side': vRule.side.name,
        'threshold': vRule.threshold,
        'action': vRule.action.name,
        if (vRule.setpoint != null) 'setpoint': vRule.setpoint,
        'minGapMinutes': vRule.minGap.inMinutes,
        if (vRule.conditions.isNotEmpty && vRule.anyCondition) 'anyCondition': true,
        if (vRule.conditions.isNotEmpty)
          'conditions': [
            for (final vCondition in vRule.conditions)
              if (vCondition.kind == AutoConditionKind.sensor)
                {
                  'kind': 'sensor',
                  'sensor': vCondition.sensorName,
                  'metric': vCondition.metric!.name,
                  'side': vCondition.side!.name,
                  'threshold': vCondition.threshold,
                }
              else
                {'kind': vCondition.kind.name},
          ],
      },
  ],
});
