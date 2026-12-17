import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/heat_keeping.dart';
import '../logic/reading.dart';
import '../logic/trends.dart';
import 'analysis_blocks.dart';
import 'key_tiles.dart';
import 'probe_chart.dart';
import 'theme.dart';
import 'units_scope.dart';
import 'week_heatmap.dart';
import 'chart_legend.dart';

/// Analyses dans le temps d'un capteur, en tuiles chiffrées : tenue en chaleur notée sur 5 et temps
/// pour perdre 1 °C, rapportés à la température de dehors quand la météo est relevée ; mois contre
/// l'an passé, pic d'humidité habituel, changement d'habitude ; puis la courbe avec l'extérieur et
/// la grille heure et jour. Une tuile n'apparaît que si les relevés le permettent.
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
    final vKeeping = heatKeeping(readings, outdoor);
    final vRecentTemps = [
      for (final vR in readings)
        if (vR.at.isAfter(vFrom)) vR.temp,
    ];
    final vInside = vRecentTemps.isEmpty
        ? readings.last.temp
        : vRecentTemps.reduce((pA, pB) => pA + pB) / vRecentTemps.length;
    final vOutsideNow = outdoor.isEmpty ? null : outdoorAt(outdoor, vNow);
    String span(Duration pSpan) => tileSpan(pSpan, pDay: vTexts.tileDayUnit);
    final vAtZero = vKeeping?.timeToLoseOne(vInside, 0);
    final vAtNow = vOutsideNow == null ? null : vKeeping?.timeToLoseOne(vInside, vOutsideNow);

    final vTiles = [
      if (vKeeping != null)
        KeyTile(
          icon: Icons.local_fire_department_outlined,
          label: vTexts.tileKeepsHeat,
          value: vTexts.tileScore(vKeeping.score),
          score: vKeeping.score,
          detail: vTexts.tileKeepsHeatDetail(vKeeping.spans),
          color: vColors.temperature,
          valueKey: const Key('trends-keeping'),
        ),
      if (vAtZero != null)
        KeyTile(
          icon: Icons.hourglass_bottom,
          label: vTexts.tileLoseOne,
          value: span(vAtZero),
          detail: vAtNow == null
              ? vTexts.tileAtZero
              : vTexts.tileAtZeroAndNow(vUnits.temp(vOutsideNow!), span(vAtNow)),
          color: vColors.humidity,
          valueKey: const Key('trends-inertia'),
        )
      else if (vInertia != null)
        KeyTile(
          icon: Icons.hourglass_bottom,
          label: vTexts.tileLoseOne,
          value: span(vInertia),
          detail: vTexts.tileWithoutWeather,
          color: vColors.humidity,
          valueKey: const Key('trends-inertia'),
        ),
      if (vMonth != null)
        KeyTile(
          icon: Icons.calendar_month,
          label: vTexts.tileThisMonth,
          value: vUnits.temp(vMonth.thisMonth),
          detail: vTexts.tileVsLastYear(vUnits.delta(vMonth.delta)),
          color: vColors.temperature,
          valueKey: const Key('trends-month'),
        ),
      if (vHabit != null)
        KeyTile(
          icon: Icons.water_drop_outlined,
          label: vTexts.tileHumidityPeak,
          value: vTexts.tileHour(vHabit.hour),
          detail: vTexts.tileTimesIn30Days(vHabit.count),
          color: vColors.humidity,
          valueKey: const Key('trends-habit'),
        ),
      if (vChange != null)
        KeyTile(
          icon: Icons.swap_vert,
          label: switch (vChange.part) {
            DayPart.night => vTexts.trendsNight,
            DayPart.day => vTexts.trendsDay,
            DayPart.evening => vTexts.trendsEvening,
          },
          value: vUnits.delta(vChange.delta),
          detail: vTexts.tileVsFortnight,
          color: vColors.warning,
          valueKey: const Key('trends-change'),
        ),
    ];

    return AnalysisCard(
      icon: Icons.timeline,
      color: vColors.humidity,
      title: vTexts.trendsTitle,
      children: [
        if (vTiles.isNotEmpty) KeyTileGrid(tiles: vTiles),
        if (vDay.length >= 2 && vOutdoorDay.length >= 2) ...[
          const SizedBox(height: 12),
          Text(vTexts.trendsOutdoorTitle, style: vTheme.titleSmall),
          ProbeChart(probe: vDay, overlay: vOutdoorDay),
          ChartLegend(
            items: [
              LegendItem(
                LegendMark.line,
                vTexts.legendRoom,
                color: Theme.of(pContext).colorScheme.primary,
              ),
              LegendItem(
                LegendMark.thinLine,
                vTexts.legendOutdoor,
                color: Theme.of(pContext).colorScheme.tertiary,
              ),
            ],
          ),
        ],
        const SizedBox(height: 12),
        Text(vTexts.trendsGridTitle, style: vTheme.titleSmall),
        WeekHeatmap(grid: weekdayHourGrid(readings), dayNames: vDayNames),
      ],
    );
  }
}
