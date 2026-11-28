import 'package:flutter/material.dart';

import '../logic/rooms.dart';

/// Grille 7 jours × 24 heures : chaque case est colorée par la température moyenne à cette heure,
/// du bleu (froid) à l'orange (chaud) ; une case sans relevé reste vide.
class WeekHeatmap extends StatelessWidget {
  const WeekHeatmap({super.key, required this.grid, required this.dayNames, this.semanticLabel});

  /// Températures moyennes : sept jours (lundi d'abord) de vingt-quatre heures.
  final List<List<double?>> grid;
  final List<String> dayNames;
  final String? semanticLabel;

  @override
  Widget build(BuildContext pContext) {
    final vStyle = Theme.of(pContext).textTheme.labelSmall;

    return Semantics(
      label: semanticLabel,
      child: Column(
        children: [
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
        ],
      ),
    );
  }

  Color _fill(double pTemp) {
    final vColor = heatColor(pTemp);

    return Color.fromARGB(255, vColor.red, vColor.green, vColor.blue);
  }
}
