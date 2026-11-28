import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/house.dart' show SensorSpot;
import '../logic/room_spots.dart';
import 'house_screen.dart' show spotName;
import 'units_scope.dart';

/// Écarts de température dans une même pièce, entre capteurs et sondes à des positions
/// différentes.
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
          Text(vTexts.spotsTitle, style: Theme.of(pContext).textTheme.titleMedium),
          for (final vRoom in rooms) ...[
            const SizedBox(height: 8),
            Text(
              vTexts.spotsSpread(vRoom.room, vUnits.delta(vRoom.spread).replaceFirst('+', '')),
              style: Theme.of(pContext).textTheme.titleSmall,
            ),
            for (final vTemp in vRoom.temps)
              Text(
                vTemp.spot == null
                    ? vTexts.spotsLine(vTemp.source, vUnits.temp(vTemp.temp))
                    : vTexts.spotsLineAt(
                        vTemp.source,
                        spotName(vTexts, vTemp.spot!),
                        vUnits.temp(vTemp.temp),
                      ),
              ),
            if (vRoom.mean != null && vRoom.temps.any((pT) => pT.spot == SensorSpot.heat))
              Text(
                vTexts.spotsMean(vUnits.temp(vRoom.mean!)),
                key: Key('spots-mean-${vRoom.room}'),
              ),
            for (final vHint in vRoom.misplaced)
              Text(
                vHint.tooWarm
                    ? vTexts.spotsMisplacedWarm(vHint.source)
                    : vTexts.spotsMisplacedCold(vHint.source),
                key: Key('spots-misplaced-${vHint.source}'),
                style: Theme.of(pContext).textTheme.bodySmall,
              ),
          ],
          if (stratifications.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(vTexts.stratTitle, style: Theme.of(pContext).textTheme.titleSmall),
            for (final vStrat in stratifications)
              Text(
                vTexts.stratLine(vStrat.room, vUnits.delta(vStrat.delta)),
                key: Key('strat-${vStrat.room}'),
              ),
            if (stratifications.any((pS) => pS.advice))
              Text(vTexts.stratAdvice, style: Theme.of(pContext).textTheme.bodySmall),
          ],
        ],
      ),
    );
  }
}
