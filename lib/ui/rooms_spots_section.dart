import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/house.dart' show SensorSpot;
import '../logic/room_spots.dart';
import 'house_screen.dart' show spotName;
import 'dashboard_title.dart';
import 'room_icons_scope.dart';
import 'units_scope.dart';

/// Écarts de température dans une même pièce, entre capteurs et sondes à des positions
/// différentes : une carte par pièce, l'écart en pastille, chaque source en pastille, les doutes
/// d'emplacement en icône avec leur texte en infobulle.
class RoomsSpotsSection extends StatelessWidget {
  const RoomsSpotsSection({super.key, required this.rooms, this.stratifications = const []});

  final List<RoomSpots> rooms;
  final List<Stratification> stratifications;

  @override
  Widget build(BuildContext pContext) {
    if (rooms.isEmpty && stratifications.isEmpty) {
      return const SizedBox.shrink();
    }
    final vTexts = AppLocalizations.of(pContext);
    final vUnits = UnitsScope.of(pContext);

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          DashboardTitle(icon: Icons.compare_arrows, text: vTexts.spotsTitle),
          for (final vRoom in rooms)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        RoomIcon(vRoom.room, size: 18),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(vRoom.room, style: Theme.of(pContext).textTheme.titleSmall),
                        ),
                        Chip(
                          visualDensity: VisualDensity.compact,
                          label: Text(
                            vTexts.spotsSpreadChip(
                              vUnits.delta(vRoom.spread).replaceFirst('+', ''),
                            ),
                          ),
                        ),
                      ],
                    ),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        for (final vTemp in vRoom.temps)
                          Chip(
                            visualDensity: VisualDensity.compact,
                            avatar: _hintIcon(vTexts, vRoom, vTemp.source),
                            label: Text(
                              vTemp.spot == null
                                  ? vTexts.spotsLine(vTemp.source, vUnits.temp(vTemp.temp))
                                  : vTexts.spotsLineAt(
                                      vTemp.source,
                                      spotName(vTexts, vTemp.spot!),
                                      vUnits.temp(vTemp.temp),
                                    ),
                            ),
                          ),
                        if (vRoom.mean != null &&
                            vRoom.temps.any((pT) => pT.spot == SensorSpot.heat))
                          Tooltip(
                            message: vTexts.spotsMean(vUnits.temp(vRoom.mean!)),
                            child: Chip(
                              key: Key('spots-mean-${vRoom.room}'),
                              visualDensity: VisualDensity.compact,
                              avatar: const Icon(Icons.functions, size: 16),
                              label: Text(vTexts.spotsMeanChip(vUnits.temp(vRoom.mean!))),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          if (stratifications.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(vTexts.stratTitle, style: Theme.of(pContext).textTheme.titleSmall),
            for (final vStrat in stratifications)
              Text(
                vTexts.stratLine(vStrat.room, vUnits.delta(vStrat.delta)),
                key: Key('strat-${vStrat.room}'),
              ),
            if (stratifications.any((pS) => pS.advice))
              Tooltip(
                message: vTexts.stratAdvice,
                child: Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Icon(
                    Icons.lightbulb_outline,
                    key: const Key('strat-advice'),
                    size: 20,
                    semanticLabel: vTexts.stratAdvice,
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }

  /// Icône d'alerte sur la source qui lit trop chaud ou trop froid pour sa pièce, texte en infobulle.
  Widget? _hintIcon(AppLocalizations pTexts, RoomSpots pRoom, String pSource) {
    final vHint = pRoom.misplaced.where((pHint) => pHint.source == pSource).firstOrNull;
    if (vHint == null) {
      return null;
    }
    final vMessage = vHint.tooWarm
        ? pTexts.spotsMisplacedWarm(vHint.source)
        : pTexts.spotsMisplacedCold(vHint.source);

    return Tooltip(
      message: vMessage,
      child: Icon(
        Icons.warning_amber_rounded,
        key: Key('spots-misplaced-$pSource'),
        size: 16,
        semanticLabel: vMessage,
      ),
    );
  }
}
