import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/first_run.dart';
import '../logic/reminders.dart';
import 'action_label.dart';
import 'dashboard_title.dart';

/// Premier lancement : présentation, rappels d'entretien à choisir et maison fictive pour essayer.
/// [onDemo] ouvre la démo ; [onDone] reçoit les rappels choisis (peut-être aucun).
class FirstRunScreen extends StatefulWidget {
  const FirstRunScreen({
    super.key,
    required this.onDemo,
    required this.onDone,
    this.clock = DateTime.now,
  });

  final VoidCallback onDemo;
  final Future<void> Function(List<Reminder> pReminders) onDone;
  final DateTime Function() clock;

  @override
  State<FirstRunScreen> createState() => _FirstRunScreenState();
}

class _FirstRunScreenState extends State<FirstRunScreen> {
  final _chosen = <String, int>{};

  String _period(AppLocalizations pTexts, int pDays) => switch (pDays) {
    0 => pTexts.firstRunNone,
    30 => pTexts.firstRunMonth,
    90 => pTexts.firstRunQuarter,
    180 => pTexts.firstRunHalf,
    _ => pTexts.firstRunYear,
  };

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);

    return Scaffold(
      appBar: AppBar(title: Text(vTexts.firstRunTitle)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(vTexts.firstRunIntro),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            key: const Key('first-run-demo'),
            onPressed: widget.onDemo,
            icon: const Icon(Icons.home_work_outlined),
            label: Text(vTexts.firstRunDemo),
          ),
          const SizedBox(height: 24),
          DashboardTitle(icon: Icons.event_repeat, text: vTexts.firstRunRemindersTitle),
          const SizedBox(height: 4),
          Text(vTexts.firstRunRemindersHint),
          for (final vName in maintenanceSuggestions)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(vName),
              trailing: DropdownButton<int>(
                key: Key('first-run-$vName'),
                value: _chosen[vName] ?? 0,
                items: [
                  for (final vDays in maintenancePeriods)
                    DropdownMenuItem(value: vDays, child: Text(_period(vTexts, vDays))),
                ],
                onChanged: (pDays) => setState(() => _chosen[vName] = pDays ?? 0),
              ),
            ),
          const SizedBox(height: 16),
          FilledButton(
            key: const Key('first-run-done'),
            onPressed: () => widget.onDone(remindersFromChoices(_chosen, widget.clock())),
            child: ActionLabel(Icons.check, vTexts.firstRunDone),
          ),
        ],
      ),
    );
  }
}
