import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/ready_goal.dart';
import '../logic/units.dart';
import '../state/plan_controller.dart';
import 'goal_sheet.dart';
import 'units_scope.dart';
import 'expandable_text.dart';

/// « Pièce prête à l'heure » : les objectifs de température par pièce et par heure, et le geste
/// pour en ajouter. La clim part seule, avant l'heure, d'après les montées mesurées.
class GoalsSection extends StatelessWidget {
  const GoalsSection({super.key, required this.plan, required this.rooms, required this.clock});

  final PlanController plan;

  /// Nom de chaque pièce, par adresse de sa clim.
  final Map<String, String> rooms;
  final DateTime Function() clock;

  String _when(AppLocalizations pTexts, String pLocale, ReadyGoal pGoal) {
    if (pGoal.once) {
      return pTexts.goalWhenOnce;
    }
    for (final vDays in GoalDays.values) {
      if (vDays != GoalDays.once &&
          goalDaysSet(vDays).length == pGoal.weekdays.length &&
          goalDaysSet(vDays).containsAll(pGoal.weekdays)) {
        return switch (vDays) {
          GoalDays.weekdays => pTexts.goalWhenWeek,
          GoalDays.weekend => pTexts.goalWhenWeekend,
          _ => pTexts.goalWhenAll,
        };
      }
    }
    final vMonday = DateTime(2024, 1, 1);
    final vDays = pGoal.weekdays.toList()..sort();

    return vDays
        .map((pDay) => DateFormat.E(pLocale).format(vMonday.add(Duration(days: pDay - 1))))
        .join(', ');
  }

  @override
  Widget build(BuildContext pContext) =>
      ListenableBuilder(listenable: plan, builder: (pContext, _) => _content(pContext));

  Widget _content(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vUnits = UnitsScope.of(pContext);
    final vTheme = Theme.of(pContext).textTheme;
    final vLocale = Localizations.localeOf(pContext).toString();
    final vNow = clock();
    final vGoals = [
      for (final vGoal in plan.goals)
        if (rooms.containsKey(vGoal.host) && !vGoal.isOver(vNow)) vGoal,
    ];

    return Card(
      key: const Key('goals'),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.alarm_on),
                const SizedBox(width: 12),
                Expanded(child: Text(vTexts.goalTitle, style: vTheme.titleMedium)),
              ],
            ),
            const SizedBox(height: 4),
            ExpandableText(vTexts.goalHint, style: vTheme.bodySmall),
            const SizedBox(height: 8),
            if (vGoals.isEmpty)
              Text(
                vTexts.goalNone(vUnits.tempCompact(21), vUnits.tempCompact(24)),
                key: const Key('goal-none'),
              ),
            for (final vGoal in vGoals) _row(pContext, vTexts, vUnits, vLocale, vGoal),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                key: const Key('goal-add'),
                icon: const Icon(Icons.add),
                label: Text(vTexts.goalAdd),
                onPressed: () =>
                    showGoalSheet(context: pContext, plan: plan, rooms: rooms, clock: clock),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _row(
    BuildContext pContext,
    AppLocalizations pTexts,
    Units pUnits,
    String pLocale,
    ReadyGoal pGoal,
  ) {
    final vDay = DateTime(clock().year, clock().month, clock().day);
    final vReady = pGoal.readyOn(vDay);
    final vLead = goalLead(pGoal, plan.readingsOfHost(pGoal.host));
    final vStart = vReady.subtract(vLead.lead);

    return ListTile(
      key: Key('goal-${pGoal.id}'),
      contentPadding: EdgeInsets.zero,
      title: Text(
        pTexts.goalLine(rooms[pGoal.host]!, pUnits.temp(pGoal.temp), pUnits.time(vReady)),
      ),
      subtitle: Text(
        '${_when(pTexts, pLocale, pGoal)} · '
        '${vLead.measured ? pTexts.goalStartShort(pUnits.time(vStart)) : pTexts.goalStartShortDefault(pUnits.time(vStart))}',
      ),
      trailing: IconButton(
        key: Key('goal-remove-${pGoal.id}'),
        tooltip: pTexts.goalRemove,
        icon: const Icon(Icons.delete_outline),
        onPressed: () => plan.removeGoal(pGoal.id),
      ),
    );
  }
}
