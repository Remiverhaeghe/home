import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/air_metrics.dart';
import '../logic/reading.dart';
import 'analysis_blocks.dart';
import 'dashboard_title.dart';
import 'key_tiles.dart';
import 'theme.dart';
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
    final vLast = readings.reduce((pA, pB) => pA.at.isAfter(pB.at) ? pA : pB);
    final vDew = dewPoint(vLast.temp, vLast.humidity);
    final vCycles = temperatureCycles(readings, now);
    final vPlacement = placementSuspicion(readings, now);
    final vRate = readingRateRatio(readings, now);
    final vMissing = daysWithoutReadings(readings, now).length;

    final vColors = HomeColors.of(pContext);
    final vBand = humidityBand(vLast.humidity);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 24),
        DashboardTitle(icon: Icons.air, text: vTexts.airTitle),
        const SizedBox(height: 8),
        KeyTileGrid(
          tiles: [
            KeyTile(
              icon: Icons.water_drop_outlined,
              label: vTexts.tileHumidity,
              value: vTexts.tileHumidityBand(vBand.name),
              detail: '${vLast.humidity.round()} %',
              color: switch (vBand) {
                HumidityBand.comfortable => vColors.good,
                HumidityBand.dry || HumidityBand.humid => vColors.humidity,
                HumidityBand.veryHumid => vColors.warning,
              },
              valueKey: const Key('air-band'),
            ),
            if (vDew != null)
              KeyTile(
                icon: Icons.grain,
                label: vTexts.tileDewPoint,
                value: vUnits.temp(vDew),
                color: vColors.humidity,
                valueKey: const Key('air-dew-point'),
              ),
            KeyTile(
              icon: Icons.opacity,
              label: vTexts.tileWater,
              value: vTexts.tileGramsPerCubicMetre(
                vNumber.format(absoluteHumidity(vLast.temp, vLast.humidity)),
              ),
              color: vColors.humidity,
              valueKey: const Key('air-absolute'),
            ),
            if (vCycles > 0)
              KeyTile(
                icon: Icons.autorenew,
                label: vTexts.tileCycles,
                value: '$vCycles',
                detail: vTexts.tileIn24Hours,
                color: vColors.temperature,
                valueKey: const Key('air-cycles'),
              ),
            if (vMissing > 0)
              KeyTile(
                icon: Icons.event_busy,
                label: vTexts.tileMissingDays,
                value: '$vMissing',
                detail: vTexts.tileOutOf30,
                color: vColors.warning,
                valueKey: const Key('air-missing'),
              ),
          ],
        ),
        if (vPlacement != null)
          InfoLine(
            icon: Icons.wb_sunny_outlined,
            color: vColors.warning,
            textKey: const Key('air-placement'),
            text: vTexts.airPlacement(vUnits.delta(vPlacement).replaceFirst('+', '')),
          ),
        if (vRate != null && isRateDrop(vRate))
          InfoLine(
            icon: Icons.battery_alert,
            color: vColors.warning,
            textKey: const Key('air-rate-drop'),
            text: vTexts.airRateDrop,
          ),
      ],
    );
  }
}
