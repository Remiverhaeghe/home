import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/insights.dart';
import '../logic/reading.dart';
import 'analysis_blocks.dart';
import 'key_tiles.dart';
import 'theme.dart';
import 'units_scope.dart';

/// Tendances d'un capteur, en tuiles : semaine, mois et année comparés aux périodes d'avant, temps
/// pour gagner 3 °C, heures les plus froides et humides. Le refroidissement se lit dans « Dans le
/// temps », rapporté à la température de dehors. Tout vient des relevés.
class InsightsSection extends StatelessWidget {
  const InsightsSection({super.key, required this.readings});

  final List<Reading> readings;

  @override
  Widget build(BuildContext pContext) {
    if (readings.length < 2) {
      return const SizedBox.shrink();
    }
    final vTexts = AppLocalizations.of(pContext);
    final vUnits = UnitsScope.of(pContext);
    final vLocale = Localizations.localeOf(pContext).toString();
    final vNumber = NumberFormat('0.0', vLocale);
    final vNow = readings.last.at;
    final vHeating = heatingTime(readings);
    final vHours = extremeHours(readings)!;
    String span(Duration pSpan) => tileSpan(pSpan, pDay: vTexts.tileDayUnit);

    final vColors = HomeColors.of(pContext);

    return AnalysisCard(
      icon: Icons.trending_up,
      color: vColors.temperature,
      title: vTexts.insightsTitle,
      children: [
        KeyTileGrid(
          tiles: [
            for (final vChange in periodChanges(readings, vNow))
              if (vChange.temp != null)
                KeyTile(
                  icon: Icons.date_range,
                  label: _periodName(vTexts, vChange.days),
                  value: vUnits.temp(vChange.temp!),
                  // Sans période d'avant, la tuile s'arrête à la valeur
                  detail: vChange.delta == null
                      ? null
                      : vTexts.tileVsBefore(vUnits.delta(vChange.delta!)),
                  color: vColors.temperature,
                  valueKey: Key('insights-period-${vChange.days}'),
                ),
            KeyTile(
              icon: Icons.local_fire_department_outlined,
              label: vTexts.tileHeating,
              value: vHeating == null ? vTexts.tileNotYet : span(vHeating.median),
              detail: vHeating == null
                  ? vTexts.tileNotMeasured
                  : vTexts.tileMedianOf(vHeating.count),
              color: vColors.temperature,
              valueKey: const Key('insights-heating'),
            ),
            KeyTile(
              icon: Icons.nightlight_outlined,
              label: vTexts.tileColdest,
              value: vTexts.tileHour(vHours.coldestHour),
              detail: vUnits.temp(vHours.coldestTemp),
              color: vColors.humidity,
              valueKey: const Key('insights-coldest'),
            ),
            KeyTile(
              icon: Icons.water_drop_outlined,
              label: vTexts.tileDampest,
              value: vTexts.tileHour(vHours.dampestHour),
              detail: '${vNumber.format(vHours.dampestHumidity)} %',
              color: vColors.humidity,
              valueKey: const Key('insights-dampest'),
            ),
          ],
        ),
      ],
    );
  }
}

String _periodName(AppLocalizations pTexts, int pDays) => switch (pDays) {
  7 => pTexts.insightsWeek,
  30 => pTexts.insightsMonth,
  _ => pTexts.insightsYear,
};
