import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/heat_field.dart';
import '../logic/room_day_dial.dart';
import 'chart_legend.dart';
import 'dashboard_title.dart';
import 'room_icons_scope.dart';
import 'units_scope.dart';

/// La journée de toutes les pièces d'un coup d'œil : une ligne par pièce, 24 cases (minuit à
/// gauche) colorées par la température moyenne de chaque heure, l'heure en cours soulignée ;
/// une règle 00, 03… 21 sous les lignes donne l'heure de chaque case.
class RoomsDayStrip extends StatelessWidget {
  const RoomsDayStrip({super.key, required this.days});

  final List<({String room, DayDial dial})> days;

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vTheme = Theme.of(pContext);
    final vUnits = UnitsScope.of(pContext);
    final vShown = [
      for (final vDay in days)
        if (!vDay.dial.isEmpty) vDay,
    ];
    if (vShown.isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      key: const Key('rooms-day-strip'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DashboardTitle(icon: Icons.view_timeline, text: vTexts.roomsDayTitle),
        const SizedBox(height: 8),
        for (final vDay in vShown)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Semantics(
              label: vTexts.roomsDayRow(
                vDay.room,
                vDay.dial.lowest!.toStringAsFixed(1),
                vDay.dial.highest!.toStringAsFixed(1),
              ),
              excludeSemantics: true,
              child: Row(
                children: [
                  RoomIcon(vDay.room, size: 16),
                  const SizedBox(width: 4),
                  SizedBox(
                    width: 84,
                    child: Text(
                      vDay.room,
                      style: vTheme.textTheme.labelMedium,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Expanded(
                    child: SizedBox(
                      height: 18,
                      child: Row(
                        // Étirées : une case sans enfant se réduirait sinon à zéro de hauteur
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (var vHour = 0; vHour < 24; vHour++)
                            Expanded(
                              child: DecoratedBox(
                                key: Key('day-cell-${vDay.room}-$vHour'),
                                decoration: BoxDecoration(
                                  color: vDay.dial.hours[vHour] == null
                                      ? vTheme.colorScheme.surfaceContainerHighest
                                      : Color(heatRampColor(vDay.dial.hours[vHour]!)),
                                  border: vHour == vDay.dial.currentHour
                                      ? Border(
                                          bottom: BorderSide(
                                            color: vTheme.colorScheme.onSurface,
                                            width: 2,
                                          ),
                                        )
                                      : null,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 72,
                    child: Text(
                      '${vUnits.tempNumber(vDay.dial.lowest!)}–${vUnits.temp(vDay.dial.highest!)}',
                      key: Key('rooms-day-range-${vDay.room}'),
                      textAlign: TextAlign.end,
                      style: vTheme.textTheme.labelSmall,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ExcludeSemantics(
          child: Row(
            key: const Key('rooms-day-hours'),
            children: [
              // Même retrait que l'icône et le nom des lignes du dessus
              const SizedBox(width: 104),
              for (var vHour = 0; vHour < 24; vHour += 3)
                Expanded(
                  child: Text(
                    vHour.toString().padLeft(2, '0'),
                    style: vTheme.textTheme.labelSmall?.copyWith(
                      color: vTheme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              // Même retrait que la colonne des valeurs à droite
              const SizedBox(width: 72),
            ],
          ),
        ),
        const SizedBox(height: 8),
        ChartLegend(
          items: [
            LegendItem(LegendMark.ramp, vTexts.legendTemp),
            LegendItem(
              LegendMark.block,
              vTexts.legendNoReading,
              color: vTheme.colorScheme.surfaceContainerHighest,
            ),
            LegendItem(LegendMark.underline, vTexts.legendNow),
          ],
        ),
        const SizedBox(height: 12),
      ],
    );
  }
}
