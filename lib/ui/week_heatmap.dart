import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/rooms.dart';
import 'units_scope.dart';

/// Grille 7 jours × 24 heures : chaque case est colorée par la température moyenne à cette heure,
/// du bleu (froid) à l'orange (chaud) ; une case sans relevé reste vide. Les heures sont
/// repérées en haut et une légende donne la température du plus froid au plus chaud.
class WeekHeatmap extends StatelessWidget {
  const WeekHeatmap({super.key, required this.grid, required this.dayNames, this.semanticLabel});

  /// Températures moyennes : sept jours (lundi d'abord) de vingt-quatre heures.
  final List<List<double?>> grid;
  final List<String> dayNames;
  final String? semanticLabel;

  @override
  Widget build(BuildContext pContext) {
    final vStyle = Theme.of(pContext).textTheme.labelSmall;
    final vTexts = AppLocalizations.of(pContext);
    final vUnits = UnitsScope.of(pContext);
    final vValues = [
      for (final vRow in grid)
        for (final vCell in vRow)
          if (vCell != null) vCell,
    ];

    return Semantics(
      label: semanticLabel,
      child: Column(
        children: [
          Row(
            children: [
              const SizedBox(width: 28),
              for (final vHour in const [0, 6, 12, 18])
                Expanded(
                  flex: 6,
                  child: Text(vTexts.chartHourTick(vHour), style: vStyle, softWrap: false),
                ),
            ],
          ),
          for (var vDay = 0; vDay < 7; vDay++)
            Row(
              children: [
                SizedBox(width: 28, child: Text(dayNames[vDay], style: vStyle)),
                for (var vHour = 0; vHour < 24; vHour++)
                  Expanded(
                    child: Container(
                      key: Key('week-$vDay-$vHour'),
                      height: 14,
                      margin: const EdgeInsets.all(0.5),
                      color: grid[vDay][vHour] == null
                          ? Theme.of(pContext).colorScheme.surfaceContainerHighest
                          : _fill(grid[vDay][vHour]!),
                    ),
                  ),
              ],
            ),
          if (vValues.isNotEmpty) ...[
            const SizedBox(height: 6),
            _legend(vUnits.temp, vValues, vStyle),
          ],
        ],
      ),
    );
  }

  Widget _legend(String Function(double) pFormat, List<double> pValues, TextStyle? pStyle) {
    final vMin = pValues.reduce((pA, pB) => pA < pB ? pA : pB);
    final vMax = pValues.reduce((pA, pB) => pA > pB ? pA : pB);

    return Row(
      key: const Key('week-legend'),
      children: [
        Text(pFormat(vMin), style: pStyle),
        const SizedBox(width: 6),
        Expanded(
          child: Container(
            height: 8,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  for (var vStep = 0; vStep <= 4; vStep++) _fill(vMin + (vMax - vMin) * vStep / 4),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 6),
        Text(pFormat(vMax), style: pStyle),
      ],
    );
  }

  Color _fill(double pTemp) {
    final vColor = heatColor(pTemp);

    return Color.fromARGB(255, vColor.red, vColor.green, vColor.blue);
  }
}
