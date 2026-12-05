import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/outdoor_now.dart';
import 'dashboard_day_hours.dart';
import 'sky_icons.dart';
import 'units_scope.dart';

/// Pluie à partir de laquelle un jour à venir affiche sa ligne de pluie.
const _rainChanceShown = 20.0;

/// Les jours à venir côte à côte : jour, ciel en icône, extrêmes, pluie, neige et vent fort.
class DashboardForecastDays extends StatelessWidget {
  const DashboardForecastDays({super.key, required this.days});

  final List<DayForecast> days;

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vTheme = Theme.of(pContext).textTheme;
    final vUnits = UnitsScope.of(pContext);
    final vDay = DateFormat.E(Localizations.localeOf(pContext).toString());

    Widget line(IconData pIcon, Color pColor, String pText) => Padding(
      padding: const EdgeInsets.only(top: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(pIcon, size: 13, color: pColor),
          const SizedBox(width: 3),
          Flexible(
            child: Text(pText, style: vTheme.bodySmall, overflow: TextOverflow.ellipsis),
          ),
        ],
      ),
    );

    return Column(
      key: const Key('dash-forecast-days'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Divider(height: 24),
        Row(
          children: [
            const Icon(Icons.calendar_month, size: 16),
            const SizedBox(width: 6),
            Text(vTexts.dashForecastTitle, style: vTheme.titleSmall),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final vForecast in days)
              Expanded(
                child: InkWell(
                  key: Key('dash-forecast-tap-${DateFormat('yyyy-MM-dd').format(vForecast.date)}'),
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => showDayHours(pContext, vForecast),
                  child: Column(
                    key: Key('dash-forecast-${DateFormat('yyyy-MM-dd').format(vForecast.date)}'),
                    children: [
                      Text(vDay.format(vForecast.date), style: vTheme.labelLarge),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Icon(
                          skyIcon(vForecast.sky, pDay: true),
                          size: 30,
                          color: skyColor(vForecast.sky, pDay: true),
                          semanticLabel: skyLabel(vTexts, vForecast.sky),
                        ),
                      ),
                      if (vForecast.tempMax != null)
                        Text(vUnits.tempCompact(vForecast.tempMax!), style: vTheme.bodyMedium),
                      if (vForecast.tempMin != null)
                        Text(
                          vUnits.tempCompact(vForecast.tempMin!),
                          style: vTheme.bodySmall?.copyWith(
                            color: vTheme.bodySmall?.color?.withValues(alpha: 0.7),
                          ),
                        ),
                      if ((vForecast.snowCm ?? 0) >= 0.1)
                        line(
                          Icons.ac_unit,
                          const Color(0xFF81D4FA),
                          vTexts.dashDaySnow((vForecast.snowCm!).toStringAsFixed(1)),
                        )
                      else if ((vForecast.rainChance ?? 0) >= _rainChanceShown ||
                          (vForecast.rainMm ?? 0) >= 0.1)
                        line(
                          Icons.water_drop,
                          const Color(0xFF42A5F5),
                          vTexts.dashDayRain(
                            (vForecast.rainChance ?? 0).round(),
                            (vForecast.rainMm ?? 0).toStringAsFixed(1),
                          ),
                        ),
                      if ((vForecast.windMaxKmh ?? 0) >= 40)
                        line(
                          Icons.air,
                          const Color(0xFF90A4AE),
                          vTexts.dashDayWind(vForecast.windMaxKmh!.round()),
                        ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}
