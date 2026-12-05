/// Essai à blanc d'une règle : dit, d'après les dernières mesures, si elle se déclencherait
/// maintenant et, sinon, ce qui la retient. Suit pas à pas les mêmes contrôles que
/// [evaluateRules], sans rien envoyer.
library;

import 'ac_units.dart';
import 'automations.dart';
import 'daikin.dart';
import 'reading.dart';

/// Résultat de l'essai, dans l'ordre des contrôles.
enum RuleVerdict {
  /// La règle se déclencherait maintenant.
  wouldFire,

  /// La clim n'est pas reliée à un capteur.
  noSensor,

  /// L'état de la clim est inconnu.
  noState,

  /// Le capteur de la clim n'a aucun relevé.
  noReading,

  /// Le dernier relevé du capteur de la clim est trop vieux.
  readingOld,

  /// La règle a déjà agi il y a moins que son délai minimal.
  tooSoon,

  /// La mesure n'a pas passé le seuil.
  thresholdNotMet,

  /// Une condition en plus ne tient pas.
  conditionNotMet,

  /// La clim est déjà réglée comme l'action le demande.
  alreadyDone,
}

/// Verdict et, pour [RuleVerdict.tooSoon], le temps restant avant que la règle puisse agir.
class RuleCheck {
  const RuleCheck(this.verdict, {this.wait});

  final RuleVerdict verdict;
  final Duration? wait;
}

/// Essai de [pRule] à l'instant [pNow]. [pStoveOn] est l'état du poêle, null s'il est inconnu.
RuleCheck runRuleCheck({
  required AutoRule pRule,
  required List<AcUnit> pUnits,
  required List<Sensor> pSensors,
  required Map<String, DaikinControl> pControls,
  required DateTime pNow,
  DateTime? pLastRun,
  bool? pStoveOn,
}) {
  final vUnit = pUnits.where((pUnit) => pUnit.host == pRule.acHost).firstOrNull;
  final vSensorName = vUnit?.sensorName;
  if (vSensorName == null) {
    return const RuleCheck(RuleVerdict.noSensor);
  }
  final vControl = pControls[pRule.acHost];
  if (vControl == null) {
    return const RuleCheck(RuleVerdict.noState);
  }
  final vReading = pSensors.where((pSensor) => pSensor.name == vSensorName).firstOrNull?.last;
  if (vReading == null) {
    return const RuleCheck(RuleVerdict.noReading);
  }
  final vAge = pNow.difference(vReading.at);
  if (vAge > maxReadingAge || vAge.isNegative) {
    return const RuleCheck(RuleVerdict.readingOld);
  }
  if (pLastRun != null && pNow.difference(pLastRun) < pRule.minGap) {
    return RuleCheck(RuleVerdict.tooSoon, wait: pRule.minGap - pNow.difference(pLastRun));
  }
  if (!pRule.isMet(vReading)) {
    return const RuleCheck(RuleVerdict.thresholdNotMet);
  }
  if (!pRule.conditionsHold(pSensors: pSensors, pStoveOn: pStoveOn, pNow: pNow)) {
    return const RuleCheck(RuleVerdict.conditionNotMet);
  }
  final vTarget = pRule.targetFor(vControl);
  if (vTarget == null || vTarget.toQuery() == vControl.toQuery()) {
    return const RuleCheck(RuleVerdict.alreadyDone);
  }

  return const RuleCheck(RuleVerdict.wouldFire);
}
