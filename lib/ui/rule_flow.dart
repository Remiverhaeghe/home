import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/automations.dart';
import 'rule_labels.dart';

/// Une règle en logigramme : les conditions l'une sous l'autre, reliées par « et », ou par « ou » entre les conditions en plus quand une seule suffit, puis l'action.
class RuleFlow extends StatelessWidget {
  const RuleFlow({super.key, required this.rule, required this.unitName, required this.number});

  final AutoRule rule;
  final String unitName;
  final String Function(double) number;

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vConditions = [
      vTexts.ruleFlowOwn(
        ruleMetricName(vTexts, rule.metric),
        ruleSideName(vTexts, rule.side),
        number(rule.threshold),
      ),
      for (final vCondition in rule.conditions) ruleConditionText(vTexts, vCondition, number),
    ];

    return RuleFlowDiagram(
      key: Key('rule-flow-${rule.key}'),
      conditions: vConditions,
      conditionIcons: [
        ruleMetricIcon(rule.metric),
        for (final vCondition in rule.conditions) ruleConditionIcon(vCondition),
      ],
      anyCondition: rule.anyCondition,
      actionText: vTexts.ruleFlowAction(unitName, ruleActionName(vTexts, rule.action)),
      actionIcon: ruleActionIcon(rule.action),
    );
  }
}

/// Icône de la mesure d'une condition.
IconData ruleMetricIcon(AutoMetric pMetric) =>
    pMetric == AutoMetric.temperature ? Icons.thermostat : Icons.water_drop;

/// Icône d'une condition en plus : la mesure d'un autre capteur, ou le poêle.
IconData ruleConditionIcon(AutoCondition pCondition) => switch (pCondition.kind) {
  AutoConditionKind.sensor => ruleMetricIcon(pCondition.metric ?? AutoMetric.temperature),
  AutoConditionKind.stoveOn => Icons.local_fire_department,
  AutoConditionKind.stoveOff => Icons.local_fire_department_outlined,
};

/// Icône de l'action sur la clim.
IconData ruleActionIcon(AutoActionKind pAction) => switch (pAction) {
  AutoActionKind.powerOff => Icons.power_settings_new,
  AutoActionKind.cool => Icons.ac_unit,
  AutoActionKind.heat => Icons.whatshot,
  AutoActionKind.auto => Icons.autorenew,
};

/// Le logigramme lui-même : une boîte par condition, reliées par « et » (ou « ou » entre les
/// conditions en plus), puis la boîte de l'action. La première condition est celle du capteur de la
/// clim ; avec [onRemove], chacune des autres porte une croix qui la retire (indice dans la liste
/// des conditions en plus). C'est ce qui sert aussi à construire la règle dans sa boîte de saisie.
class RuleFlowDiagram extends StatelessWidget {
  const RuleFlowDiagram({
    super.key,
    required this.conditions,
    required this.anyCondition,
    required this.actionText,
    this.onRemove,
    this.conditionIcons,
    this.actionIcon,
  });

  final List<String> conditions;
  final bool anyCondition;
  final String actionText;

  /// Une icône par condition, dans le même ordre ; une icône neutre quand elle manque.
  final List<IconData>? conditionIcons;
  final IconData? actionIcon;
  final void Function(int pExtraIndex)? onRemove;

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vScheme = Theme.of(pContext).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var vIndex = 0; vIndex < conditions.length; vIndex++) ...[
          if (vIndex > 0)
            _Link(text: anyCondition && vIndex > 1 ? vTexts.ruleFlowOr : vTexts.ruleFlowAnd),
          _Box(
            text: conditions[vIndex],
            color: vScheme.secondaryContainer,
            accent: vScheme.secondary,
            icon: conditionIcons != null && vIndex < conditionIcons!.length
                ? conditionIcons![vIndex]
                : Icons.rule,
            onRemove: vIndex > 0 && onRemove != null ? () => onRemove!(vIndex - 1) : null,
            removeTooltip: vTexts.ruleCondRemove,
          ),
        ],
        const _Link(),
        _Box(
          text: actionText,
          color: vScheme.primaryContainer,
          accent: vScheme.primary,
          icon: actionIcon ?? Icons.bolt,
          bold: true,
        ),
      ],
    );
  }
}

class _Box extends StatelessWidget {
  const _Box({
    required this.text,
    required this.color,
    required this.accent,
    required this.icon,
    this.bold = false,
    this.onRemove,
    this.removeTooltip,
  });

  final String text;
  final Color color;

  /// Teinte de la pastille d'icône et du filet de la boîte.
  final Color accent;
  final IconData icon;
  final bool bold;
  final VoidCallback? onRemove;
  final String? removeTooltip;

  @override
  Widget build(BuildContext pContext) => Container(
    padding: const EdgeInsets.fromLTRB(8, 8, 12, 8),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.55),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: accent.withValues(alpha: 0.35)),
    ),
    child: Row(
      children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(color: accent.withValues(alpha: 0.22), shape: BoxShape.circle),
          child: Icon(icon, size: 20, color: accent),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: bold ? const TextStyle(fontWeight: FontWeight.w600) : null,
          ),
        ),
        if (onRemove != null)
          IconButton(
            tooltip: removeTooltip,
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.close, size: 18),
            onPressed: onRemove,
          ),
      ],
    ),
  );
}

/// Trait qui relie deux boîtes, avec une flèche et, entre deux conditions, une pastille « et » ou
/// « ou ».
class _Link extends StatelessWidget {
  const _Link({this.text});

  final String? text;

  @override
  Widget build(BuildContext pContext) {
    final vScheme = Theme.of(pContext).colorScheme;
    final vLine = Container(width: 2, height: 8, color: vScheme.outlineVariant);

    return Column(
      children: [
        vLine,
        if (text != null)
          DecoratedBox(
            decoration: BoxDecoration(
              color: vScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
              child: Text(text!, style: Theme.of(pContext).textTheme.labelMedium),
            ),
          ),
        if (text != null) vLine,
        Icon(Icons.arrow_downward, size: 16, color: vScheme.outline),
      ],
    );
  }
}
