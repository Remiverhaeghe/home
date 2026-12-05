import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/reading.dart';
import '../logic/trends.dart';
import 'analysis_blocks.dart';
import 'probe_chart.dart';
import 'theme.dart';
import 'units_scope.dart';
import 'week_heatmap.dart';

/// Analyses dans le temps d'un capteur : mois contre l'an passé, courbe avec l'extérieur, grille
/// heure et jour, pic d'humidité habituel, inertie et changement d'habitude. Une ligne n'apparaît
/// que si les relevés le permettent.
class TrendsSection extends StatelessWidget {
  const TrendsSection({super.key, required this.readings, this.outdoor = const []});

  final List<Reading> readings;
  final List<Reading> outdoor;

  @override
  Widget build(BuildContext pContext) {
    if (readings.length < 2) {
      return const SizedBox.shrink();
    }
    final vTexts = AppLocalizations.of(pContext);
    final vUnits = UnitsScope.of(pContext);
    final vTheme = Theme.of(pContext).textTheme;
    final vNow = readings.last.at;
    final vMonth = monthVsLastYear(readings, vNow);
    final vHabit = humidityHabit(readings);
    final vInertia = inertiaPerDegree(readings);
    final vChange = behaviourChange(readings, vNow);
    final vFrom = vNow.subtract(const Duration(hours: 24));
    final vDay = [
      for (final vR in readings)
        if (vR.at.isAfter(vFrom)) (at: vR.at, temp: vR.temp),
    ];
    final vOutdoorDay = [
      for (final vR in outdoor)
        if (vR.at.isAfter(vFrom) && !vR.at.isAfter(vNow)) (at: vR.at, temp: vR.temp),
    ];
    final vDays = DateFormat.E(Localizations.localeOf(pContext).toString());
    // Le 1er janvier 2024 est un lundi : sept jours de suite donnent les noms de la semaine
    final vDayNames = [
      for (var vIndex = 0; vIndex < 7; vIndex++)
        vDays.format(DateTime(2024, 1, 1 + vIndex)).substring(0, 3),
    ];

    final vColors = HomeColors.of(pContext);

    return AnalysisCard(
      icon: Icons.timeline,
      color: vColors.humidity,
      title: vTexts.trendsTitle,
      children: [
        if (vMonth != null)
          InfoLine(
            icon: Icons.calendar_month,
            textKey: const Key('trends-month'),
            text: vTexts.trendsMonth(vUnits.temp(vMonth.thisMonth), vUnits.delta(vMonth.delta)),
          ),
        if (vHabit != null)
          InfoLine(
            icon: Icons.schedule,
            color: vColors.humidity,
            textKey: const Key('trends-habit'),
            text: vTexts.trendsHabit(vHabit.hour, vHabit.count),
          ),
        if (vInertia != null)
          InfoLine(
            icon: Icons.hourglass_bottom,
            textKey: const Key('trends-inertia'),
            text: vTexts.trendsInertia(vInertia.inMinutes),
          ),
        if (vChange != null)
          InfoLine(
            icon: Icons.swap_vert,
            color: vColors.warning,
            textKey: const Key('trends-change'),
            text: vTexts.trendsChange(switch (vChange.part) {
              DayPart.night => vTexts.trendsNight,
              DayPart.day => vTexts.trendsDay,
              DayPart.evening => vTexts.trendsEvening,
            }, vUnits.delta(vChange.delta)),
          ),
        if (vDay.length >= 2 && vOutdoorDay.length >= 2) ...[
          const SizedBox(height: 12),
          Text(vTexts.trendsOutdoorTitle, style: vTheme.titleSmall),
          ProbeChart(probe: vDay, overlay: vOutdoorDay),
          Text(vTexts.trendsOutdoorHint, style: vTheme.bodySmall),
        ],
        const SizedBox(height: 12),
        Text(vTexts.trendsGridTitle, style: vTheme.titleSmall),
        WeekHeatmap(grid: weekdayHourGrid(readings), dayNames: vDayNames),
      ],
    );
  }
}
