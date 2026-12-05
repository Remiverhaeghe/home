import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/analysis.dart';
import '../logic/reading.dart';
import '../logic/weather.dart';
import 'analysis_blocks.dart';
import 'theme.dart';
import 'units_scope.dart';

/// Jours de relevés pris en compte dans les analyses.
const analysisDays = 30;

/// Analyses d'un capteur sur les trente derniers jours : confort, humidité absolue, risque de
/// moisissure et anomalies.
class AnalysisSection extends StatelessWidget {
  const AnalysisSection({super.key, required this.readings, this.outdoor = const []});

  final List<Reading> readings;

  /// Relevés extérieurs de la météo ; vides tant que la récupération n'est pas autorisée.
  final List<Reading> outdoor;

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vLocale = Localizations.localeOf(pContext).toString();
    final vNumber = NumberFormat('0.#', vLocale);
    final vDate = DateFormat.MMMd(vLocale).add_Hm();
    if (readings.length < 2) {
      return const SizedBox.shrink();
    }
    final vFrom = readings.last.at.subtract(const Duration(days: analysisDays));
    final vRecent = readings.where((pReading) => !pReading.at.isBefore(vFrom)).toList();
    final vComfort = comfortHours(vRecent);
    final vMold = moldRisk(vRecent);
    final vAnomalies = findAnomalies(vRecent);
    final vLast = readings.last;
    final vOutdoor = compareWithOutdoor(vRecent, outdoor);
    final vDamping = vOutdoor?.damping;

    final vColors = HomeColors.of(pContext);

    return AnalysisCard(
      icon: Icons.insights,
      color: vColors.good,
      title: vTexts.analysisTitle(analysisDays),
      children: [
        InfoLine(
          icon: Icons.check_circle_outline,
          color: vColors.good,
          text: vTexts.analysisComfort(
            vNumber.format(vComfort.comfortHours.round()),
            vNumber.format(vComfort.totalHours.round()),
            (vComfort.share * 100).round(),
          ),
        ),
        InfoLine(
          icon: Icons.water_drop_outlined,
          color: vColors.humidity,
          text: vTexts.analysisAbsolute(
            vNumber.format(absoluteHumidity(vLast.temp, vLast.humidity)),
          ),
        ),
        InfoLine(
          icon: vMold.level == MoldLevel.low ? Icons.shield_outlined : Icons.warning_amber,
          color: vMold.level == MoldLevel.low ? vColors.good : vColors.warning,
          text: switch (vMold.level) {
            MoldLevel.low => vTexts.analysisMoldLow,
            MoldLevel.watch => vTexts.analysisMoldWatch(
              vNumber.format(vMold.longestHours.round()),
            ),
            MoldLevel.high => vTexts.analysisMoldHigh(vNumber.format(vMold.longestHours.round())),
          },
        ),
        if (vOutdoor != null)
          InfoLine(
            icon: Icons.thermostat,
            color: vColors.temperature,
            text: vTexts.analysisOutdoor(
              UnitsScope.of(pContext).delta(vOutdoor.meanDelta),
              vOutdoor.hours,
            ),
          ),
        if (vDamping != null)
          InfoLine(icon: Icons.waves, text: vTexts.analysisDamping((vDamping * 100).round())),
        if (vAnomalies.isEmpty)
          InfoLine(icon: Icons.check, text: vTexts.analysisNoAnomaly)
        else
          for (final vAnomaly in vAnomalies.take(3))
            InfoLine(
              icon: Icons.error_outline,
              color: vColors.warning,
              text: switch (vAnomaly.kind) {
                AnomalyKind.stuck => vTexts.analysisStuck(vDate.format(vAnomaly.at)),
                AnomalyKind.jump => vTexts.analysisJump(vDate.format(vAnomaly.at)),
              },
            ),
      ],
    );
  }
}
