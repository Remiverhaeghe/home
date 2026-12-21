import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/window_rules.dart';
import '../state/window_rules_controller.dart';
import 'action_label.dart';
import 'dashboard_title.dart';
import 'units_scope.dart';
import 'value_slider.dart';
import 'expandable_text.dart';

/// Réglage de la détection d'une fenêtre ouverte : trois curseurs et un retour aux valeurs de départ.
class WindowRulesSection extends StatelessWidget {
  const WindowRulesSection({super.key, required this.controller});

  final WindowRulesController controller;

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vNumber = NumberFormat('0.0', Localizations.localeOf(pContext).toString());
    final vUnits = UnitsScope.of(pContext);
    String drop(double pValue) => vTexts.windowRulesDropValue(
      '${vNumber.format(vUnits.deltaFromCelsius(pValue))} ${vUnits.symbol}',
    );

    return ListenableBuilder(
      listenable: controller,
      builder: (pContext, _) {
        final vRules = controller.rules;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            DashboardTitle(icon: Icons.window, text: vTexts.windowRulesTitle),
            const SizedBox(height: 4),
            ExpandableText(vTexts.windowRulesHelp),
            const SizedBox(height: 8),
            ValueSlider(
              key: const Key('window-drop'),
              title: vTexts.windowRulesDrop,
              valueText: drop(vRules.dropDegrees),
              value: vRules.dropDegrees,
              min: windowDropRange.min,
              max: windowDropRange.max,
              minText: drop(windowDropRange.min),
              maxText: drop(windowDropRange.max),
              divisions: 9,
              onChanged: controller.setDrop,
            ),
            ValueSlider(
              key: const Key('window-within'),
              title: vTexts.windowRulesWithin,
              valueText: vTexts.windowRulesMinutes(vRules.withinMinutes),
              value: vRules.withinMinutes.toDouble(),
              min: windowWithinRange.min.toDouble(),
              max: windowWithinRange.max.toDouble(),
              minText: vTexts.windowRulesMinutes(windowWithinRange.min),
              maxText: vTexts.windowRulesMinutes(windowWithinRange.max),
              divisions: 10,
              onChanged: (pValue) => controller.setWithin(pValue.round()),
            ),
            ValueSlider(
              key: const Key('window-min'),
              title: vTexts.windowRulesMin,
              valueText: vTexts.windowRulesMinutes(vRules.minMinutes),
              value: vRules.minMinutes.toDouble(),
              min: windowMinRange.min.toDouble(),
              max: windowMinRange.max.toDouble(),
              minText: vTexts.windowRulesMinutes(windowMinRange.min),
              maxText: vTexts.windowRulesMinutes(windowMinRange.max),
              divisions: 7,
              onChanged: (pValue) => controller.setMin(pValue.round()),
            ),
            TextButton(
              key: const Key('window-reset'),
              onPressed: controller.reset,
              child: ActionLabel(Icons.restart_alt, vTexts.windowRulesReset),
            ),
          ],
        );
      },
    );
  }
}
