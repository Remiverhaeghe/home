import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/insights.dart';
import '../logic/reading.dart';
import 'analysis_blocks.dart';
import 'theme.dart';
import 'units_scope.dart';

/// Tendances d'un capteur : semaine, mois et année comparés aux périodes d'avant, temps de
/// chauffe, vitesse de refroidissement et heures les plus froides et humides. Tout vient des
/// relevés ; une ligne sans relevé suffisant dit ce qui manque au lieu de deviner.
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
    final vCooling = coolingRate(readings);
    final vHours = extremeHours(readings)!;

    final vColors = HomeColors.of(pContext);

    return AnalysisCard(
      icon: Icons.trending_up,
      color: vColors.temperature,
      title: vTexts.insightsTitle,
      children: [
        for (final vChange in periodChanges(readings, vNow))
          if (vChange.temp != null)
            InfoLine(
              icon: Icons.date_range,
              // Sans période d'avant, la ligne s'arrête à la valeur
              text: vChange.delta == null
                  ? vTexts.insightsPeriodAlone(
                      _periodName(vTexts, vChange.days),
                      vUnits.temp(vChange.temp!),
                    )
                  : vTexts.insightsPeriod(
                      _periodName(vTexts, vChange.days),
                      vUnits.temp(vChange.temp!),
                      vTexts.insightsDelta(vUnits.delta(vChange.delta!)),
                    ),
            ),
        InfoLine(
          icon: Icons.local_fire_department_outlined,
          color: vColors.temperature,
          text: vHeating == null
              ? vTexts.insightsHeatingNone
              : vTexts.insightsHeating(vHeating.median.inMinutes, vHeating.count),
        ),
        if (vCooling != null)
          InfoLine(
            icon: Icons.ac_unit,
            color: vColors.humidity,
            text: vTexts.insightsCooling(vUnits.delta(-vCooling)),
          ),
        InfoLine(
          icon: Icons.nightlight_outlined,
          color: vColors.humidity,
          text: vTexts.insightsColdest(vHours.coldestHour, vUnits.temp(vHours.coldestTemp)),
        ),
        InfoLine(
          icon: Icons.water_drop_outlined,
          color: vColors.humidity,
          text: vTexts.insightsDampest(vHours.dampestHour, vNumber.format(vHours.dampestHumidity)),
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
