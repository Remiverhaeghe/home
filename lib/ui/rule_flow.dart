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

    return Column(
      key: Key('rule-flow-${rule.key}'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var vIndex = 0; vIndex < vConditions.length; vIndex++) ...[
          if (vIndex > 0)
            _Link(
              text: rule.anyCondition && vIndex > 1 ? vTexts.ruleFlowOr : vTexts.ruleFlowAnd,
            ),
          _Box(text: vConditions[vIndex], color: vScheme.secondaryContainer),
        ],
        const _Link(),
        _Box(
          text: vTexts.ruleFlowAction(unitName, ruleActionName(vTexts, rule.action)),
          color: vScheme.primaryContainer,
          bold: true,
        ),
      ],
    );
  }
}

class _Box extends StatelessWidget {
  const _Box({required this.text, required this.color, this.bold = false});

  final String text;
  final Color color;
  final bool bold;

  @override
  Widget build(BuildContext pContext) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(10)),
    child: Text(
      text,
      textAlign: TextAlign.center,
      style: bold ? const TextStyle(fontWeight: FontWeight.w600) : null,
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
