import '../l10n/gen/app_localizations.dart';
import '../logic/automations.dart';

String ruleMetricName(AppLocalizations pTexts, AutoMetric pMetric) =>
    pMetric == AutoMetric.humidity ? pTexts.ruleHumidity : pTexts.ruleTemperature;

String ruleSideName(AppLocalizations pTexts, AutoSide pSide) =>
    pSide == AutoSide.above ? pTexts.ruleAbove : pTexts.ruleBelow;

String ruleActionName(AppLocalizations pTexts, AutoActionKind pAction) => switch (pAction) {
  AutoActionKind.powerOff => pTexts.ruleActionOff,
  AutoActionKind.cool => pTexts.ruleActionCool,
  AutoActionKind.heat => pTexts.ruleActionHeat,
  AutoActionKind.auto => pTexts.ruleActionAuto,
};

/// Texte d'une condition en plus : l'état du poêle, ou la mesure d'un autre capteur.
String ruleConditionText(AppLocalizations pTexts, AutoCondition pCondition, String Function(double) pNumber) =>
    switch (pCondition.kind) {
      AutoConditionKind.stoveOn => pTexts.ruleCondStoveOn,
      AutoConditionKind.stoveOff => pTexts.ruleCondStoveOff,
      AutoConditionKind.sensor => pTexts.ruleCondSensorLine(
        pCondition.sensorName!,
        ruleMetricName(pTexts, pCondition.metric!),
        ruleSideName(pTexts, pCondition.side!),
        pNumber(pCondition.threshold!),
      ),
    };
