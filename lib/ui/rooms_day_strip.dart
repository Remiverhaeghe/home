import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/heat_field.dart';
import '../logic/room_day_dial.dart';
import 'room_icons_scope.dart';

/// La journée de toutes les pièces d'un coup d'œil : une ligne par pièce, 24 cases (minuit à
/// gauche) colorées par la température moyenne de chaque heure, l'heure en cours soulignée.
class RoomsDayStrip extends StatelessWidget {
  const RoomsDayStrip({super.key, required this.days});

  final List<({String room, DayDial dial})> days;

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vTheme = Theme.of(pContext);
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
        Text(vTexts.roomsDayTitle, style: vTheme.textTheme.titleMedium),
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
                        children: [
                          for (var vHour = 0; vHour < 24; vHour++)
                            Expanded(
                              child: DecoratedBox(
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
                ],
              ),
            ),
          ),
        Text(vTexts.roomsDayHint, style: vTheme.textTheme.labelSmall),
        const SizedBox(height: 12),
      ],
    );
  }
}
