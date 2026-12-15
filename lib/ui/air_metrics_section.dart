import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/air_metrics.dart';
import '../logic/reading.dart';
import 'dashboard_title.dart';
import 'units_scope.dart';

/// Air et santé d'un capteur : point de rosée, humidité absolue, tranche d'humidité, cycles de
/// chauffe, emplacement suspect, relevés qui se raréfient et jours sans relevé. Une ligne
/// n'apparaît que si les relevés le permettent.
class AirMetricsSection extends StatelessWidget {
  const AirMetricsSection({super.key, required this.readings, required this.now});

  final List<Reading> readings;
  final DateTime now;

  @override
  Widget build(BuildContext pContext) {
    if (readings.isEmpty) {
      return const SizedBox.shrink();
    }
    final vTexts = AppLocalizations.of(pContext);
    final vUnits = UnitsScope.of(pContext);
    final vNumber = NumberFormat('0.0', Localizations.localeOf(pContext).toString());
    final vTheme = Theme.of(pContext).textTheme;
    final vLast = readings.reduce((pA, pB) => pA.at.isAfter(pB.at) ? pA : pB);
    final vDew = dewPoint(vLast.temp, vLast.humidity);
    final vCycles = temperatureCycles(readings, now);
    final vPlacement = placementSuspicion(readings, now);
    final vRate = readingRateRatio(readings, now);
    final vMissing = daysWithoutReadings(readings, now).length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 24),
        DashboardTitle(icon: Icons.air, text: vTexts.airTitle),
        const SizedBox(height: 8),
        Text(vTexts.airBandLine(humidityBand(vLast.humidity).name), key: const Key('air-band')),
        if (vDew != null)
          Text(vTexts.airDewPoint(vUnits.temp(vDew)), key: const Key('air-dew-point')),
        Text(
          vTexts.airAbsolute(vNumber.format(absoluteHumidity(vLast.temp, vLast.humidity))),
          key: const Key('air-absolute'),
        ),
        if (vCycles > 0) Text(vTexts.airCycles(vCycles), key: const Key('air-cycles')),
        if (vPlacement != null)
          Text(
            vTexts.airPlacement(vUnits.delta(vPlacement).replaceFirst('+', '')),
            key: const Key('air-placement'),
          ),
        if (vRate != null && isRateDrop(vRate))
          Text(vTexts.airRateDrop, key: const Key('air-rate-drop')),
        if (vMissing > 0) Text(vTexts.airMissingDays(vMissing), key: const Key('air-missing')),
      ],
    );
  }
}
