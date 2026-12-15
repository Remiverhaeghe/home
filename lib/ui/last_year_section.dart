import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/last_year.dart';
import '../logic/reading.dart';
import 'dashboard_title.dart';
import 'units_scope.dart';

/// Les trente derniers jours d'un capteur contre les mêmes dates l'an dernier.
class LastYearSection extends StatelessWidget {
  const LastYearSection({super.key, required this.readings, required this.now});

  final List<Reading> readings;
  final DateTime now;

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vUnits = UnitsScope.of(pContext);
    final vNumber = NumberFormat('0', Localizations.localeOf(pContext).toString());
    final vCompare = sameWindowLastYear(readings, now);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 16),
        DashboardTitle(icon: Icons.history, text: vTexts.lastYearTitle),
        const SizedBox(height: 8),
        if (vCompare == null)
          Text(vTexts.lastYearNone, key: const Key('last-year-none'))
        else
          Text(
            vTexts.lastYearLine(
              vCompare.days,
              vUnits.temp(vCompare.tempNow),
              vNumber.format(vCompare.humidityNow),
              vUnits.temp(vCompare.tempBefore),
              vNumber.format(vCompare.humidityBefore),
              vUnits.delta(vCompare.tempDelta),
            ),
            key: const Key('last-year-line'),
          ),
      ],
    );
  }
}
