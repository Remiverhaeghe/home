import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/insights.dart';
import '../logic/reading.dart';
import '../logic/why_cold.dart';
import 'dashboard_title.dart';
import 'units_scope.dart';

/// Explique en quelques lignes pourquoi la pièce est froide, d'après ses relevés, le dehors et la
/// vitesse de refroidissement des autres pièces. Invisible quand la pièce n'est pas froide.
class WhyColdSection extends StatelessWidget {
  const WhyColdSection({
    super.key,
    required this.sensor,
    required this.others,
    required this.outdoor,
    required this.now,
  });

  final Sensor sensor;
  final List<Sensor> others;
  final List<Reading> outdoor;
  final DateTime now;

  @override
  Widget build(BuildContext pContext) {
    final vRates = <double>[];
    for (final vOther in others) {
      final vRate = vOther.name == sensor.name ? null : coolingRate(vOther.readings);
      if (vRate != null) {
        vRates.add(vRate);
      }
    }
    final vHouseRate = vRates.isEmpty ? null : vRates.reduce((pA, pB) => pA + pB) / vRates.length;
    final vReadings = sensor.readings;
    if (vReadings.isEmpty ||
        vReadings.last.temp >= coldBelow ||
        now.difference(vReadings.last.at) > coldMaxAge) {
      return const SizedBox.shrink();
    }
    final vFound = whyCold(
      pReadings: vReadings,
      pNow: now,
      pOutdoor: outdoor,
      pHouseRate: vHouseRate,
    );
    final vTexts = AppLocalizations.of(pContext);
    final vUnits = UnitsScope.of(pContext);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 24),
        DashboardTitle(icon: Icons.help_outline, text: vTexts.whyColdTitle),
        const SizedBox(height: 8),
        if (vFound.isEmpty) Text(vTexts.whyColdNone),
        for (final vItem in vFound)
          Text(switch (vItem.cause) {
            ColdCause.windowOpen => vTexts.whyColdWindow(vUnits.delta(vItem.value)),
            ColdCause.outdoorCold => vTexts.whyColdOutdoor(vUnits.temp(vItem.value)),
            ColdCause.coolsFast => vTexts.whyColdFast(vUnits.delta(vItem.value)),
            ColdCause.slowHeating => vTexts.whyColdSlow(vItem.value.round()),
          }),
      ],
    );
  }
}
