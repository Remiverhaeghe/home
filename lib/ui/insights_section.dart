import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/insights.dart';
import '../logic/reading.dart';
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

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 24),
        Text(vTexts.insightsTitle, style: Theme.of(pContext).textTheme.titleMedium),
        const SizedBox(height: 8),
        for (final vChange in periodChanges(readings, vNow))
          if (vChange.temp != null)
            Text(
              vTexts.insightsPeriod(
                switch (vChange.days) {
                  7 => vTexts.insightsWeek,
                  30 => vTexts.insightsMonth,
                  _ => vTexts.insightsYear,
                },
                vUnits.temp(vChange.temp!),
                vChange.delta == null
                    ? vTexts.insightsNoPrevious
                    : vTexts.insightsDelta(vUnits.delta(vChange.delta!)),
              ),
            ),
        Text(
          vHeating == null
              ? vTexts.insightsHeatingNone
              : vTexts.insightsHeating(vHeating.median.inMinutes, vHeating.count),
        ),
        if (vCooling != null) Text(vTexts.insightsCooling(vUnits.delta(-vCooling))),
        Text(vTexts.insightsColdest(vHours.coldestHour, vUnits.temp(vHours.coldestTemp))),
        Text(
          vTexts.insightsDampest(vHours.dampestHour, vNumber.format(vHours.dampestHumidity)),
        ),
      ],
    );
  }
}
