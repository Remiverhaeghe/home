import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/outdoor_now.dart';
import 'sky_icons.dart';
import 'sparkline.dart';
import 'theme.dart';
import 'units_scope.dart';

/// Une heure sur [hoursStep] est montrée : huit lignes par jour tiennent sans défiler.
const hoursStep = 3;

/// Ouvre le détail heure par heure d'un jour à venir.
Future<void> showDayHours(BuildContext pContext, DayForecast pDay) => showModalBottomSheet<void>(
  context: pContext,
  isScrollControlled: true,
  builder: (_) => DayHoursSheet(day: pDay),
);

/// Heure par heure : ciel en icône, température, pluie, neige et vent.
class DayHoursSheet extends StatelessWidget {
  const DayHoursSheet({super.key, required this.day});

  final DayForecast day;

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vTheme = Theme.of(pContext).textTheme;
    final vUnits = UnitsScope.of(pContext);
    final vLocale = Localizations.localeOf(pContext).toString();
    final vTemps = [
      for (final vHour in day.hours)
        if (vHour.temp != null) vHour.temp!,
    ];
    final vHours = [
      for (final vHour in day.hours)
        if (vHour.at.hour % hoursStep == 0) vHour,
    ];

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          key: const Key('dash-day-hours'),
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              vTexts.dashDayHoursTitle(DateFormat.MMMEd(vLocale).format(day.date)),
              style: vTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            if (vTemps.length >= 2) ...[
              Sparkline(
                values: vTemps,
                color: temperatureTone(vTemps.reduce((pA, pB) => pA + pB) / vTemps.length),
                height: 56,
              ),
              Text(
                vTexts.dashHoursChart(
                  vUnits.tempCompact(vTemps.reduce(math.min)),
                  vUnits.tempCompact(vTemps.reduce(math.max)),
                ),
                key: const Key('dash-hours-chart'),
                style: vTheme.bodySmall,
              ),
              const SizedBox(height: 8),
            ],
            if (vHours.isEmpty)
              Text(vTexts.dashHoursNone)
            else
              for (final vHour in vHours)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    key: Key('dash-hour-${vHour.at.hour}'),
                    children: [
                      SizedBox(
                        width: 44,
                        child: Text(
                          DateFormat.Hm(vLocale).format(vHour.at),
                          style: vTheme.labelLarge,
                        ),
                      ),
                      Icon(
                        skyIcon(vHour.sky, pDay: vHour.at.hour >= 7 && vHour.at.hour < 20),
                        color: skyColor(vHour.sky, pDay: vHour.at.hour >= 7 && vHour.at.hour < 20),
                        semanticLabel: skyLabel(vTexts, vHour.sky),
                      ),
                      const SizedBox(width: 12),
                      SizedBox(
                        width: 64,
                        child: Text(vHour.temp == null ? '' : vUnits.tempCompact(vHour.temp!)),
                      ),
                      Expanded(
                        child: Wrap(
                          spacing: 10,
                          children: [
                            if ((vHour.snowCm ?? 0) >= 0.1)
                              _Bit(
                                Icons.ac_unit,
                                const Color(0xFF81D4FA),
                                vTexts.dashDaySnow(vHour.snowCm!.toStringAsFixed(1)),
                              )
                            else if ((vHour.rainChance ?? 0) >= 20 || (vHour.rainMm ?? 0) >= 0.1)
                              _Bit(
                                Icons.water_drop,
                                const Color(0xFF42A5F5),
                                vTexts.dashDayRain(
                                  (vHour.rainChance ?? 0).round(),
                                  (vHour.rainMm ?? 0).toStringAsFixed(1),
                                ),
                              ),
                            if ((vHour.windKmh ?? 0) >= 30)
                              _Bit(
                                Icons.air,
                                const Color(0xFF90A4AE),
                                vTexts.dashDayWind(vHour.windKmh!.round()),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
          ],
        ),
      ),
    );
  }
}

class _Bit extends StatelessWidget {
  const _Bit(this.icon, this.color, this.text);

  final IconData icon;
  final Color color;
  final String text;

  @override
  Widget build(BuildContext pContext) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 14, color: color),
      const SizedBox(width: 3),
      Text(text, style: Theme.of(pContext).textTheme.bodySmall),
    ],
  );
}
