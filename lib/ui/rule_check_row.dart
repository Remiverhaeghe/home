import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/automations.dart';
import '../logic/rule_check.dart';
import '../state/plan_controller.dart';

/// Sous une règle : sa dernière commande et un essai à blanc qui dit si elle se déclencherait
/// maintenant, et sinon ce qui la retient.
class RuleCheckRow extends StatefulWidget {
  const RuleCheckRow({
    super.key,
    required this.plan,
    required this.rule,
    this.clock = DateTime.now,
  });

  final PlanController plan;
  final AutoRule rule;
  final DateTime Function() clock;

  @override
  State<RuleCheckRow> createState() => _RuleCheckRowState();
}

class _RuleCheckRowState extends State<RuleCheckRow> {
  RuleCheck? _check;

  String _verdictText(AppLocalizations pTexts, RuleCheck pCheck) => switch (pCheck.verdict) {
    RuleVerdict.wouldFire => pTexts.ruleCheckWouldFire,
    RuleVerdict.noSensor => pTexts.ruleCheckNoSensor,
    RuleVerdict.noState => pTexts.ruleCheckNoState,
    RuleVerdict.noReading => pTexts.ruleCheckNoReading,
    RuleVerdict.readingOld => pTexts.ruleCheckReadingOld,
    RuleVerdict.tooSoon => pTexts.ruleCheckTooSoon((pCheck.wait!.inMinutes + 1)),
    RuleVerdict.thresholdNotMet => pTexts.ruleCheckThreshold,
    RuleVerdict.conditionNotMet => pTexts.ruleCheckCondition,
    RuleVerdict.alreadyDone => pTexts.ruleCheckAlreadyDone,
  };

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vLast = widget.plan.lastRunOf(widget.rule);
    final vLocale = Localizations.localeOf(pContext).toString();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          vLast == null
              ? vTexts.ruleNeverRun
              : vTexts.ruleLastRun(DateFormat.MMMd(vLocale).add_Hm().format(vLast)),
          key: Key('rule-last-${widget.rule.key}'),
          style: Theme.of(pContext).textTheme.bodySmall,
        ),
        TextButton.icon(
          key: Key('rule-test-${widget.rule.key}'),
          onPressed: () =>
              setState(() => _check = widget.plan.checkRule(widget.rule, widget.clock())),
          icon: const Icon(Icons.fact_check_outlined),
          label: Text(vTexts.ruleTest),
        ),
        if (_check != null)
          Text(_verdictText(vTexts, _check!), key: Key('rule-verdict-${widget.rule.key}')),
      ],
    );
  }
}
