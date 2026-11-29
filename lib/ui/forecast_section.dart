import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/month_forecast.dart';
import '../state/ac_controller.dart';
import '../state/pellet_controller.dart';

/// Ce que le chauffage coûtera à la fin du mois au rythme actuel, et le rappel de commander des
/// pellets quand le stock tient moins de trois semaines.
class ForecastSection extends StatelessWidget {
  const ForecastSection({super.key, required this.ac, required this.pellet, required this.now});

  final AcController ac;
  final PelletController? pellet;
  final DateTime now;

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vTheme = Theme.of(pContext).textTheme;
    final vMoney = NumberFormat('0.00', Localizations.localeOf(pContext).toString());
    final vHosts = [for (final vUnit in ac.units) vUnit.host];
    final vRuns = pellet?.runs;
    final vStove = pellet?.stove == null || vRuns == null
        ? null
        : vRuns.costFor(vRuns.kgFor(vRuns.hoursSince(DateTime(now.year, now.month), now)));
    final vClim = vHosts.isEmpty ? null : ac.runs.totalCost(vHosts, now.day, now);
    final vForecast = monthForecast(pClim: vClim, pStove: vStove, pNow: now);
    final vReorderDays = vRuns?.autonomyDays(now);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(vTexts.forecastTitle, style: vTheme.titleSmall),
        if (vForecast == null)
          Text(vTexts.forecastNone, key: const Key('forecast-none'))
        else ...[
          Text(
            vTexts.forecastLine(
              vMoney.format(vForecast.projected),
              vMoney.format(vForecast.spent),
              vForecast.daysElapsed.floor(),
            ),
            key: const Key('forecast-line'),
          ),
          if (!vForecast.reliable)
            Text(
              vTexts.forecastRough,
              key: const Key('forecast-rough'),
              style: vTheme.bodySmall,
            ),
        ],
        if (vRuns != null && vRuns.needsReorder(now) && vReorderDays != null)
          Text(
            vTexts.reorderLine(vReorderDays.floor()),
            key: const Key('reorder-line'),
          ),
      ],
    );
  }
}
