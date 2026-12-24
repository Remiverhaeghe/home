import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/reading_check.dart';
import '../state/sensors_controller.dart';
import 'action_label.dart';
import 'dashboard_title.dart';
import 'expandable_text.dart';
import 'units_scope.dart';

/// Contrôle des relevés de tous les capteurs : cherche les mesures impossibles, du futur ou en
/// double, et les retire en un geste. Rien n'est retiré sans que le résultat ait été montré.
class ReadingsCheckSection extends StatefulWidget {
  const ReadingsCheckSection({super.key, required this.controller, required this.clock});

  final SensorsController controller;
  final DateTime Function() clock;

  @override
  State<ReadingsCheckSection> createState() => _ReadingsCheckSectionState();
}

class _ReadingsCheckSectionState extends State<ReadingsCheckSection> {
  ReadingIssues? _issues;
  int? _repaired;

  void _check() => setState(() {
    var vTotal = const ReadingIssues();
    for (final vSensor in widget.controller.sensors) {
      vTotal += checkReadings(vSensor.readings, widget.clock());
    }
    _issues = vTotal;
    _repaired = null;
  });

  Future<void> _repair() async {
    final vCount = await widget.controller.repairReadings(widget.clock());
    if (mounted) {
      setState(() {
        _repaired = vCount;
        _issues = null;
      });
    }
  }

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vUnits = UnitsScope.of(pContext);
    final vIssues = _issues;
    final vRepaired = _repaired;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DashboardTitle(icon: Icons.fact_check_outlined, text: vTexts.readingsCheckTitle),
        const SizedBox(height: 8),
        ExpandableText(vTexts.readingsCheckHint(vUnits.tempCompact(-40), vUnits.tempCompact(80))),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: [
            OutlinedButton(
              key: const Key('readings-check-run'),
              onPressed: _check,
              child: ActionLabel(Icons.play_arrow, vTexts.readingsCheckRun),
            ),
            if (vIssues != null && vIssues.total > 0)
              FilledButton(
                key: const Key('readings-check-repair'),
                onPressed: _repair,
                child: ActionLabel(Icons.build_outlined, vTexts.readingsCheckRepair),
              ),
          ],
        ),
        if (vIssues != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              vIssues.total == 0
                  ? vTexts.readingsCheckClean
                  : vTexts.readingsCheckFound(
                      vIssues.total,
                      vIssues.outOfRange,
                      vIssues.future,
                      vIssues.duplicates,
                    ),
              key: const Key('readings-check-result'),
            ),
          ),
        if (vRepaired != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              vTexts.readingsCheckRepaired(vRepaired),
              key: const Key('readings-check-repaired'),
            ),
          ),
      ],
    );
  }
}
