import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/boost.dart';
import '../logic/ready_goal.dart';
import '../state/plan_controller.dart';
import 'units_scope.dart';

/// Jours d'un objectif, en trois choix simples.
enum GoalDays { once, weekdays, weekend, all }

Set<int> goalDaysSet(GoalDays pDays) => switch (pDays) {
  GoalDays.once => const {},
  GoalDays.weekdays => const {1, 2, 3, 4, 5},
  GoalDays.weekend => const {6, 7},
  GoalDays.all => const {1, 2, 3, 4, 5, 6, 7},
};

/// Feuille « Nouvel objectif » : la pièce, la température, l'heure et les jours. Les raccourcis
/// remplissent heure et température d'un toucher (matin, soir ; bain pour une salle de bain).
Future<void> showGoalSheet({
  required BuildContext context,
  required PlanController plan,
  required Map<String, String> rooms,
  required DateTime Function() clock,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  builder: (pContext) => GoalSheet(plan: plan, rooms: rooms, clock: clock),
);

class GoalSheet extends StatefulWidget {
  const GoalSheet({super.key, required this.plan, required this.rooms, required this.clock});

  final PlanController plan;

  /// Nom de chaque pièce, par adresse de sa clim.
  final Map<String, String> rooms;
  final DateTime Function() clock;

  @override
  State<GoalSheet> createState() => _GoalSheetState();
}

class _GoalSheetState extends State<GoalSheet> {
  static const _lowest = 15.0;
  static const _highest = 28.0;

  late String _host = widget.rooms.keys.first;
  double _temp = 21;
  TimeOfDay _time = const TimeOfDay(hour: 7, minute: 0);
  GoalDays _days = GoalDays.weekdays;

  bool get _bathroom => isBathroom(widget.rooms[_host] ?? '');

  /// Matin puis soir ; la salle de bain monte plus haut.
  List<({TimeOfDay time, double temp})> get _presets {
    final vTemp = _bathroom ? 24.0 : 21.0;

    return [
      (time: const TimeOfDay(hour: 7, minute: 0), temp: vTemp),
      (time: const TimeOfDay(hour: 19, minute: 0), temp: vTemp),
    ];
  }

  ReadyGoal _goal() {
    final vNow = widget.clock();
    final vMinute = _time.hour * 60 + _time.minute;
    var vDate = DateTime(vNow.year, vNow.month, vNow.day);
    if (!DateTime(vDate.year, vDate.month, vDate.day, 0, vMinute).isAfter(vNow)) {
      vDate = vDate.add(const Duration(days: 1));
    }

    return ReadyGoal(
      id: vNow.millisecondsSinceEpoch,
      host: _host,
      temp: _temp,
      minute: vMinute,
      weekdays: goalDaysSet(_days),
      date: _days == GoalDays.once ? goalDayKey(vDate) : null,
    );
  }

  Future<void> _pickTime() async {
    final vPicked = await showTimePicker(context: context, initialTime: _time);
    if (vPicked != null) {
      setState(() => _time = vPicked);
    }
  }

  String _daysLabel(AppLocalizations pTexts, GoalDays pDays) => switch (pDays) {
    GoalDays.once => pTexts.goalWhenOnce,
    GoalDays.weekdays => pTexts.goalWhenWeek,
    GoalDays.weekend => pTexts.goalWhenWeekend,
    GoalDays.all => pTexts.goalWhenAll,
  };

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vUnits = UnitsScope.of(pContext);
    final vTheme = Theme.of(pContext).textTheme;
    final vNow = widget.clock();
    final vGoal = _goal();
    final vLead = goalLead(vGoal, widget.plan.readingsOfHost(_host));
    final vReady = DateTime(vNow.year, vNow.month, vNow.day, 0, vGoal.minute);

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          8,
          16,
          16 + MediaQuery.of(pContext).viewInsets.bottom,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(vTexts.goalSheetTitle, style: vTheme.titleMedium),
              const SizedBox(height: 8),
              if (widget.rooms.length > 1)
                DropdownButton<String>(
                  key: const Key('goal-room'),
                  value: _host,
                  isExpanded: true,
                  items: [
                    for (final vEntry in widget.rooms.entries)
                      DropdownMenuItem(value: vEntry.key, child: Text(vEntry.value)),
                  ],
                  onChanged: (pValue) => setState(() => _host = pValue ?? _host),
                ),
              Wrap(
                spacing: 8,
                children: [
                  for (final (vIndex, vPreset) in _presets.indexed)
                    ActionChip(
                      key: Key('goal-preset-$vIndex'),
                      label: Text(
                        '${vUnits.time(DateTime(2026, 1, 1, vPreset.time.hour, vPreset.time.minute))}'
                        ' · ${vUnits.temp(vPreset.temp)}',
                      ),
                      onPressed: () => setState(() {
                        _time = vPreset.time;
                        _temp = vPreset.temp;
                      }),
                    ),
                ],
              ),
              Row(
                children: [
                  IconButton(
                    key: const Key('goal-less'),
                    icon: const Icon(Icons.remove_circle_outline),
                    onPressed: _temp - 0.5 < _lowest ? null : () => setState(() => _temp -= 0.5),
                  ),
                  Expanded(
                    child: Text(
                      vTexts.heatReadyTarget(vUnits.temp(_temp)),
                      key: const Key('goal-temp'),
                      textAlign: TextAlign.center,
                    ),
                  ),
                  IconButton(
                    key: const Key('goal-more'),
                    icon: const Icon(Icons.add_circle_outline),
                    onPressed: _temp + 0.5 > _highest ? null : () => setState(() => _temp += 0.5),
                  ),
                ],
              ),
              TextButton.icon(
                key: const Key('goal-time'),
                icon: const Icon(Icons.schedule),
                label: Text(vTexts.heatReadyTime(_time.format(pContext))),
                onPressed: _pickTime,
              ),
              Wrap(
                spacing: 8,
                children: [
                  for (final vDays in GoalDays.values)
                    ChoiceChip(
                      key: Key('goal-days-${vDays.name}'),
                      label: Text(_daysLabel(vTexts, vDays)),
                      selected: _days == vDays,
                      onSelected: (_) => setState(() => _days = vDays),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                vLead.measured
                    ? vTexts.goalStartMeasured(
                        vUnits.time(vReady.subtract(vLead.lead)),
                        vLead.runs,
                      )
                    : vTexts.goalStartDefault(
                        vUnits.time(vReady.subtract(vLead.lead)),
                        vLead.lead.inMinutes,
                      ),
                key: const Key('goal-start'),
                style: vTheme.bodySmall,
              ),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton(
                  key: const Key('goal-save'),
                  onPressed: () async {
                    final vNavigator = Navigator.of(pContext);
                    await widget.plan.addGoal(_goal(), widget.clock());
                    vNavigator.pop();
                  },
                  child: Text(vTexts.goalSave),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
