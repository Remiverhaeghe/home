import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/analysis.dart';
import '../logic/reading.dart';
import '../logic/weather.dart';
import 'analysis_blocks.dart';
import 'key_tiles.dart';
import 'theme.dart';
import 'units_scope.dart';

/// Jours de relevés pris en compte dans les analyses.
const analysisDays = 30;

/// Analyses d'un capteur sur les trente derniers jours, en tuiles : confort, risque de moisissure,
/// écart avec dehors et amortissement, fiabilité des mesures. L'eau dans l'air se lit dans « Air et
/// capteur ».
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
    final vOutdoor = compareWithOutdoor(vRecent, outdoor);
    final vDamping = vOutdoor?.damping;

    final vColors = HomeColors.of(pContext);

    final vFirstAnomaly = vAnomalies.firstOrNull;

    return AnalysisCard(
      icon: Icons.insights,
      color: vColors.good,
      title: vTexts.analysisTitle(analysisDays),
      children: [
        KeyTileGrid(
          tiles: [
            KeyTile(
              icon: Icons.check_circle_outline,
              label: vTexts.tileComfort,
              value: '${(vComfort.share * 100).round()} %',
              detail: vTexts.tileHoursOf(
                vNumber.format(vComfort.comfortHours.round()),
                vNumber.format(vComfort.totalHours.round()),
              ),
              color: vColors.good,
              valueKey: const Key('analysis-comfort'),
            ),
            KeyTile(
              icon: vMold.level == MoldLevel.low ? Icons.shield_outlined : Icons.warning_amber,
              label: vTexts.tileMold,
              value: vMold.level == MoldLevel.low
                  ? vTexts.tileMoldNone
                  : vTexts.tileHoursValue(vNumber.format(vMold.longestHours.round())),
              detail: switch (vMold.level) {
                MoldLevel.low => null,
                MoldLevel.watch => vTexts.tileMoldWatch,
                MoldLevel.high => vTexts.tileMoldHigh,
              },
              color: vMold.level == MoldLevel.low ? vColors.good : vColors.warning,
              valueKey: const Key('analysis-mold'),
            ),
            if (vOutdoor != null)
              KeyTile(
                icon: Icons.thermostat,
                label: vTexts.tileOutdoorGap,
                value: UnitsScope.of(pContext).delta(vOutdoor.meanDelta),
                detail: vTexts.tileOverHours(vOutdoor.hours),
                color: vColors.temperature,
                valueKey: const Key('analysis-outdoor'),
              ),
            if (vDamping != null)
              KeyTile(
                icon: Icons.waves,
                label: vTexts.tileDamping,
                value: '${(vDamping * 100).round()} %',
                detail: vTexts.tileDampingDetail,
                valueKey: const Key('analysis-damping'),
              ),
            KeyTile(
              icon: vFirstAnomaly == null ? Icons.check : Icons.error_outline,
              label: vTexts.tileMeasures,
              value: vFirstAnomaly == null
                  ? vTexts.tileMeasuresOk
                  : vTexts.tileAnomalies(vAnomalies.length),
              detail: switch (vFirstAnomaly?.kind) {
                AnomalyKind.stuck => vTexts.tileStuck(vDate.format(vFirstAnomaly!.at)),
                AnomalyKind.jump => vTexts.tileJump(vDate.format(vFirstAnomaly!.at)),
                null => null,
              },
              color: vFirstAnomaly == null ? vColors.good : vColors.warning,
              valueKey: const Key('analysis-anomalies'),
            ),
          ],
        ),
      ],
    );
  }
}
