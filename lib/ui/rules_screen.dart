import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/automations.dart';
import '../logic/ac_units.dart';
import '../state/ac_controller.dart';
import '../state/plan_controller.dart';
import 'rule_dialog.dart';
import 'rule_check_row.dart';
import 'rule_flow.dart';
import 'rule_labels.dart';

/// Règles de seuil : quand l'humidité ou la température du capteur passe un seuil, la clim reçoit
/// une action.
class RulesScreen extends StatelessWidget {
  const RulesScreen({
    super.key,
    required this.plan,
    required this.ac,
    this.sensorNames = const [],
    this.cloudUnits = const [],
  });

  final PlanController plan;
  final AcController ac;

  /// Capteurs proposés pour une condition en plus.
  final List<String> sensorNames;

  /// Clims du compte Daikin : leurs règles ne portent que sur la température.
  final List<AcUnit> cloudUnits;

  List<AcUnit> get _allUnits => [...ac.units, ...cloudUnits];

  String _unitName(AutoRule pRule) =>
      _allUnits.where((pUnit) => pUnit.host == pRule.acHost).firstOrNull?.name ?? pRule.acHost;

  Future<void> _add(BuildContext pContext) async {
    final vRule = await showDialog<AutoRule>(
      context: pContext,
      builder: (_) => RuleDialog(
        units: _allUnits,
        existing: plan.rules,
        sensorNames: sensorNames,
        cloudHosts: {for (final vUnit in cloudUnits) vUnit.host},
      ),
    );
    if (vRule != null) {
      await plan.setRules([...plan.rules, vRule]);
    }
  }

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vNumber = NumberFormat('0.#', Localizations.localeOf(pContext).toString());

    return Scaffold(
      appBar: AppBar(title: Text(vTexts.rulesTitle)),
      floatingActionButton: _allUnits.isEmpty
          ? null
          : FloatingActionButton.extended(
              onPressed: () => _add(pContext),
              icon: const Icon(Icons.add),
              label: Text(vTexts.rulesAdd),
            ),
      body: ListenableBuilder(
        listenable: plan,
        builder: (pContext, _) {
          if (_allUnits.isEmpty) {
            return Padding(padding: const EdgeInsets.all(16), child: Text(vTexts.planNoUnits));
          }
          if (plan.rules.isEmpty) {
            return Padding(padding: const EdgeInsets.all(16), child: Text(vTexts.rulesEmpty));
          }

          return ListView(
            children: [
              for (final vRule in plan.rules)
                ExpansionTile(
                  key: Key('rule-${vRule.key}'),
                  title: Text(vRule.name),
                  subtitle: Text(
                    vTexts.ruleSummary(
                      _unitName(vRule),
                      ruleMetricName(vTexts, vRule.metric),
                      ruleSideName(vTexts, vRule.side),
                      vNumber.format(vRule.threshold),
                      ruleActionName(vTexts, vRule.action),
                    ),
                  ),
                  childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  children: [
                    RuleFlow(rule: vRule, unitName: _unitName(vRule), number: vNumber.format),
                    RuleCheckRow(plan: plan, rule: vRule),
                    Align(
                      alignment: Alignment.centerRight,
                      child: IconButton(
                        tooltip: vTexts.ruleRemove,
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () => plan.setRules([
                          for (final vOther in plan.rules)
                            if (vOther != vRule) vOther,
                        ]),
                      ),
                    ),
                  ],
                ),
            ],
          );
        },
      ),
    );
  }
}
