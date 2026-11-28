import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/room_spots.dart';
import 'house_screen.dart' show spotName;
import 'units_scope.dart';

/// Écarts de température dans une même pièce, entre capteurs et sondes à des positions
/// différentes.
class RoomsSpotsSection extends StatelessWidget {
  const RoomsSpotsSection({super.key, required this.rooms});

  final List<RoomSpots> rooms;

  @override
  Widget build(BuildContext pContext) {
    if (rooms.isEmpty) {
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
          ],
        ],
      ),
    );
  }
}
