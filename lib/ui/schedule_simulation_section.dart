import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/house_calendar.dart' show DayKind;
import '../logic/schedule_tools.dart';
import '../state/plan_controller.dart';
import 'schedule_screen.dart' show profileLabel;
import 'dashboard_title.dart';
import 'units_scope.dart';

/// Ce que le planning d'une pièce ferait un des sept prochains jours, calendrier compris : à
/// quelle heure quel profil et quelle température.
class ScheduleSimulationSection extends StatefulWidget {
  const ScheduleSimulationSection({
    super.key,
    required this.plan,
    required this.host,
    this.clock = DateTime.now,
  });

  final PlanController plan;

  /// Adresse de la clim de la pièce.
  final String host;
  final DateTime Function() clock;

  @override
  State<ScheduleSimulationSection> createState() => _ScheduleSimulationSectionState();
}

class _ScheduleSimulationSectionState extends State<ScheduleSimulationSection> {
  var _offset = 0;

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vUnits = UnitsScope.of(pContext);
    final vLocale = Localizations.localeOf(pContext).toString();
    final vRoom = widget.plan.roomOf(widget.host);
    if (vRoom == null) {
      return const SizedBox.shrink();
    }
    final vToday = widget.clock();
    final vDay = DateTime(vToday.year, vToday.month, vToday.day + _offset);
    final vChanges = daySimulation(vRoom.schedule, vDay, pCalendar: widget.plan.calendar);
    final vFormat = DateFormat.E(vLocale);

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          DashboardTitle(icon: Icons.event_note, text: vTexts.simulationTitle),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              for (var vIndex = 0; vIndex < 7; vIndex++)
                ChoiceChip(
                  key: Key('sim-day-$vIndex'),
                  label: Text(
                    vIndex == 0
                        ? vTexts.simulationToday
                        : vFormat.format(DateTime(vToday.year, vToday.month, vToday.day + vIndex)),
                  ),
                  selected: _offset == vIndex,
                  onSelected: (_) => setState(() => _offset = vIndex),
                ),
            ],
          ),
          const SizedBox(height: 8),
          for (final vChange in vChanges)
            Text(
              vTexts.simulationLine(
                '${(vChange.minute ~/ 60).toString().padLeft(2, '0')}:'
                '${(vChange.minute % 60).toString().padLeft(2, '0')}',
                profileLabel(vTexts, vChange.profile),
                vUnits.temp(vRoom.targets.of(vChange.profile)),
              ),
              key: Key('sim-${vChange.minute}'),
            ),
          if (widget.plan.calendar.kindOf(vDay) != DayKind.normal)
            Text(vTexts.simulationSpecialDay, style: Theme.of(pContext).textTheme.bodySmall),
        ],
      ),
    );
  }
}
