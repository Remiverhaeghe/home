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
    final vScheme = Theme.of(pContext).colorScheme;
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
      anyCondition: rule.anyCondition,
      actionText: vTexts.ruleFlowAction(unitName, ruleActionName(vTexts, rule.action)),
    );
  }
}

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
  });

  final List<String> conditions;
  final bool anyCondition;
  final String actionText;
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
            onRemove: vIndex > 0 && onRemove != null ? () => onRemove!(vIndex - 1) : null,
            removeTooltip: vTexts.ruleCondRemove,
          ),
        ],
        const _Link(),
        _Box(text: actionText, color: vScheme.primaryContainer, bold: true),
      ],
    );
  }
}

class _Box extends StatelessWidget {
  const _Box({
    required this.text,
    required this.color,
    this.bold = false,
    this.onRemove,
    this.removeTooltip,
  });

  final String text;
  final Color color;
  final bool bold;
  final VoidCallback? onRemove;
  final String? removeTooltip;

  @override
  Widget build(BuildContext pContext) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(10)),
    child: Row(
      children: [
        Expanded(
          child: Text(
            text,
            textAlign: TextAlign.center,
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

class _Link extends StatelessWidget {
  const _Link({this.text});

  final String? text;

  @override
  Widget build(BuildContext pContext) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 2),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Icon(Icons.arrow_downward, size: 16),
        if (text != null) ...[const SizedBox(width: 4), Text(text!)],
      ],
    ),
  );
}
