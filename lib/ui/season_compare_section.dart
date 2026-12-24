import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/reading.dart';
import '../logic/season_compare.dart';
import 'analysis_blocks.dart';
import 'theme.dart';
import 'units_scope.dart';

/// Température moyenne et jours frais de la saison en cours face à la même période de la saison
/// précédente, pour une pièce. Rien ne s'affiche tant que l'une des deux manque de relevés.
class SeasonCompareSection extends StatelessWidget {
  const SeasonCompareSection({super.key, required this.readings, required this.now});

  /// Relevés des capteurs de la pièce.
  final List<Reading> readings;
  final DateTime now;

  @override
  Widget build(BuildContext pContext) {
    final vComparison = compareSeasons(readings, now);
    if (vComparison == null) {
      return const SizedBox.shrink();
    }
    final vTexts = AppLocalizations.of(pContext);
    final vUnits = UnitsScope.of(pContext);
    final vOne = NumberFormat('0.0', Localizations.localeOf(pContext).toString());
    final vGap = vComparison.tempGap;
    final vGapText = '${vOne.format(vUnits.deltaFromCelsius(vGap.abs()))} ${vUnits.symbol}';

    final vColors = HomeColors.of(pContext);

    return AnalysisCard(
      icon: Icons.compare_arrows,
      color: vColors.temperature,
      title: vTexts.seasonCompareTitle,
      children: [
        InfoLine(
          icon: Icons.date_range,
          textKey: const Key('season-compare-line'),
          text: vTexts.seasonCompareLine(
            vComparison.elapsedDays,
            vUnits.temp(vComparison.current.meanTemp),
            vComparison.current.coolDays,
            vUnits.temp(vComparison.previous.meanTemp),
            vComparison.previous.coolDays,
            vUnits.tempCompact(coolDayBelow),
          ),
        ),
        InfoLine(
          icon: vGap.abs() < 0.5
              ? Icons.drag_handle
              : vGap > 0
              ? Icons.arrow_upward
              : Icons.arrow_downward,
          color: vGap.abs() < 0.5
              ? null
              : vGap > 0
              ? vColors.temperature
              : vColors.humidity,
          textKey: const Key('season-compare-gap'),
          text: vGap.abs() < 0.5
              ? vTexts.seasonCompareSame
              : vGap > 0
              ? vTexts.seasonCompareWarmer(vGapText)
              : vTexts.seasonCompareColder(vGapText),
        ),
      ],
    );
  }
}
