import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/ac_units.dart';
import '../logic/automations.dart';
import '../logic/rule_form.dart';
import '../logic/units.dart';
import 'action_label.dart';
import 'expandable_text.dart';
import 'rule_flow.dart';
import 'rule_labels.dart';
import 'units_scope.dart';

/// Boîte de saisie d'une règle : clim, seuil du capteur de la clim, conditions en plus, action.
class RuleDialog extends StatefulWidget {
  const RuleDialog({
    super.key,
    required this.units,
    required this.existing,
    this.sensorNames = const [],
    this.cloudHosts = const {},
  });

  final List<AcUnit> units;
  final List<AutoRule> existing;

  /// Capteurs proposés pour une condition en plus.
  final List<String> sensorNames;

  /// Adresses des clims du compte Daikin : pas d'humidité, donc la température seulement.
  final Set<String> cloudHosts;

  @override
  State<RuleDialog> createState() => RuleDialogState();
}

class RuleDialogState extends State<RuleDialog> {
  final _name = TextEditingController();
  final _threshold = TextEditingController();
  final _setpoint = TextEditingController();
  late String _host = widget.units.first.host;
  var _metric = AutoMetric.humidity;
  var _side = AutoSide.above;
  var _action = AutoActionKind.powerOff;
  RuleProblem? _problem;
  final _conditions = <AutoCondition>[];
  var _anyCondition = false;
  final _condThreshold = TextEditingController();
  var _addingSensor = false;
  String? _condSensor;
  var _condMetric = AutoMetric.temperature;
  var _condSide = AutoSide.above;
  var _condBad = false;

  @override
  void dispose() {
    _name.dispose();
    _threshold.dispose();
    _setpoint.dispose();
    _condThreshold.dispose();
    super.dispose();
  }

  void _save() {
    final vBuilt = buildRule(
      pName: _name.text,
      pAcHost: _host,
      pMetric: _metric,
      pSide: _side,
      pThreshold: _threshold.text,
      pAction: _action,
      pSetpoint: _setpoint.text,
      pExisting: widget.existing,
      pConditions: List.of(_conditions),
      pAnyCondition: _anyCondition,
    );
    if (vBuilt.rule != null) {
      Navigator.pop(context, vBuilt.rule);
    } else {
      setState(() => _problem = vBuilt.problem);
    }
  }

  void _addSensorCondition() {
    final vCondition = buildSensorCondition(
      pSensorName: _condSensor ?? widget.sensorNames.first,
      pMetric: _condMetric,
      pSide: _condSide,
      pThreshold: _condThreshold.text,
    );
    setState(() {
      _condBad = vCondition == null;
      if (vCondition != null) {
        _conditions.add(vCondition);
        _addingSensor = false;
        _condThreshold.clear();
      }
    });
  }

  Widget _conditionsSection(BuildContext pContext, AppLocalizations pTexts) {
    final vNumber = NumberFormat('0.#', Localizations.localeOf(pContext).toString());

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 12),
        Text(pTexts.ruleConditionsTitle, style: Theme.of(pContext).textTheme.titleSmall),
        if (_conditions.isNotEmpty) ...[
          const SizedBox(height: 8),
          RuleFlowDiagram(
            key: const Key('rule-blocks'),
            conditions: [
              pTexts.ruleFlowOwn(
                ruleMetricName(pTexts, _metric),
                ruleSideName(pTexts, _side),
                _threshold.text.trim().isEmpty ? '…' : _threshold.text.trim(),
              ),
              for (final vCondition in _conditions)
                ruleConditionText(pTexts, vCondition, vNumber.format),
            ],
            conditionIcons: [
              ruleMetricIcon(_metric),
              for (final vCondition in _conditions) ruleConditionIcon(vCondition),
            ],
            actionIcon: ruleActionIcon(_action),
            anyCondition: _anyCondition,
            actionText: pTexts.ruleFlowAction(
              widget.units.firstWhere((pUnit) => pUnit.host == _host).name,
              ruleActionName(pTexts, _action),
            ),
            onRemove: (pIndex) => setState(() => _conditions.removeAt(pIndex)),
          ),
          const SizedBox(height: 8),
        ],
        if (_conditions.length > 1)
          Wrap(
            spacing: 8,
            children: [
              ChoiceChip(
                key: const Key('cond-mode-all'),
                label: Text(pTexts.ruleCondModeAll),
                selected: !_anyCondition,
                onSelected: (_) => setState(() => _anyCondition = false),
              ),
              ChoiceChip(
                key: const Key('cond-mode-any'),
                label: Text(pTexts.ruleCondModeAny),
                selected: _anyCondition,
                onSelected: (_) => setState(() => _anyCondition = true),
              ),
            ],
          ),
        Wrap(
          spacing: 8,
          children: [
            if (!_conditions.any((pC) => pC.kind != AutoConditionKind.sensor)) ...[
              ActionChip(
                key: const Key('cond-stove-on'),
                label: Text(pTexts.ruleCondStoveOn),
                onPressed: () =>
                    setState(() => _conditions.add(const AutoCondition.stove(pOn: true))),
              ),
              ActionChip(
                key: const Key('cond-stove-off'),
                label: Text(pTexts.ruleCondStoveOff),
                onPressed: () =>
                    setState(() => _conditions.add(const AutoCondition.stove(pOn: false))),
              ),
            ],
            if (widget.sensorNames.isNotEmpty)
              ActionChip(
                key: const Key('cond-sensor'),
                label: Text(pTexts.ruleCondSensor),
                onPressed: () => setState(() => _addingSensor = true),
              ),
          ],
        ),
        if (_addingSensor) ...[
          DropdownButton<String>(
            key: const Key('cond-sensor-pick'),
            value: _condSensor ?? widget.sensorNames.first,
            isExpanded: true,
            items: [
              for (final vName in widget.sensorNames)
                DropdownMenuItem(value: vName, child: Text(vName)),
            ],
            onChanged: (pName) => setState(() => _condSensor = pName),
          ),
          Wrap(
            spacing: 8,
            children: [
              for (final vMetric in AutoMetric.values)
                ChoiceChip(
                  label: Text(ruleMetricName(pTexts, vMetric)),
                  selected: _condMetric == vMetric,
                  onSelected: (_) => setState(() => _condMetric = vMetric),
                ),
              for (final vSide in AutoSide.values)
                ChoiceChip(
                  label: Text(ruleSideName(pTexts, vSide)),
                  selected: _condSide == vSide,
                  onSelected: (_) => setState(() => _condSide = vSide),
                ),
            ],
          ),
          TextField(
            key: const Key('cond-threshold'),
            controller: _condThreshold,
            keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
            decoration: InputDecoration(labelText: pTexts.ruleThresholdLabel),
          ),
          if (_condBad)
            Text(
              pTexts.ruleCondProblem,
              style: TextStyle(color: Theme.of(pContext).colorScheme.error),
            ),
          TextButton(
            key: const Key('cond-add'),
            onPressed: _addSensorCondition,
            child: ActionLabel(Icons.add, pTexts.ruleCondAdd),
          ),
        ],
      ],
    );
  }

  String? _problemText(AppLocalizations pTexts, Units pUnits) => switch (_problem) {
    null => null,
    RuleProblem.noThreshold => pTexts.ruleProblemThreshold,
    RuleProblem.thresholdOutOfRange => pTexts.ruleProblemRange(
      pUnits.tempCompact(-30),
      pUnits.tempCompact(60),
    ),
    RuleProblem.badSetpoint => pTexts.ruleProblemSetpoint(
      pUnits.tempCompact(10),
      pUnits.tempCompact(32),
    ),
  };

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);

    return AlertDialog(
      title: Text(vTexts.rulesAdd),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _name,
              decoration: InputDecoration(labelText: vTexts.ruleNameLabel),
            ),
            if (widget.units.length > 1)
              DropdownButton<String>(
                value: _host,
                isExpanded: true,
                items: [
                  for (final vUnit in widget.units)
                    DropdownMenuItem(value: vUnit.host, child: Text(vUnit.name)),
                ],
                onChanged: (pHost) => setState(() {
                  _host = pHost ?? _host;
                  if (widget.cloudHosts.contains(_host)) {
                    _metric = AutoMetric.temperature;
                  }
                }),
              ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                for (final vMetric in AutoMetric.values)
                  if (vMetric == AutoMetric.temperature || !widget.cloudHosts.contains(_host))
                    ChoiceChip(
                      label: Text(ruleMetricName(vTexts, vMetric)),
                      selected: _metric == vMetric,
                      onSelected: (_) => setState(() => _metric = vMetric),
                    ),
              ],
            ),
            if (widget.cloudHosts.contains(_host))
              ExpandableText(vTexts.ruleCloudHint, style: Theme.of(pContext).textTheme.bodySmall),
            Wrap(
              spacing: 8,
              children: [
                for (final vSide in AutoSide.values)
                  ChoiceChip(
                    label: Text(ruleSideName(vTexts, vSide)),
                    selected: _side == vSide,
                    onSelected: (_) => setState(() => _side = vSide),
                  ),
              ],
            ),
            TextField(
              controller: _threshold,
              onChanged: (_) => setState(() {}),
              keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
              decoration: InputDecoration(labelText: vTexts.ruleThresholdLabel),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                for (final vAction in AutoActionKind.values)
                  ChoiceChip(
                    label: Text(ruleActionName(vTexts, vAction)),
                    selected: _action == vAction,
                    onSelected: (_) => setState(() => _action = vAction),
                  ),
              ],
            ),
            if (_action != AutoActionKind.powerOff)
              TextField(
                controller: _setpoint,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(labelText: vTexts.ruleSetpointLabel),
              ),
            _conditionsSection(pContext, vTexts),
            if (_problemText(vTexts, UnitsScope.of(pContext)) case final String vMessage)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  vMessage,
                  style: TextStyle(color: Theme.of(pContext).colorScheme.error),
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(pContext),
          child: ActionLabel(Icons.close, vTexts.scheduleCancel),
        ),
        FilledButton(onPressed: _save, child: ActionLabel(Icons.check, vTexts.scheduleSave)),
      ],
    );
  }
}
