import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/clim_offset.dart';
import 'dashboard_title.dart';
import 'units_scope.dart';

/// Écart de chaque clim avec les capteurs de sa pièce, quand il dépasse [climOffsetMin].
class RoomsClimOffsets extends StatelessWidget {
  const RoomsClimOffsets({super.key, required this.offsets});

  final List<ClimOffset> offsets;

  @override
  Widget build(BuildContext pContext) {
    final vShown = [
      for (final vOffset in offsets)
        if (vOffset.gap.abs() >= climOffsetMin) vOffset,
    ];
    if (vShown.isEmpty) {
      return const SizedBox.shrink();
    }
    final vTexts = AppLocalizations.of(pContext);
    final vUnits = UnitsScope.of(pContext);

    return Padding(
      key: const Key('rooms-clim-offsets'),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  vTexts.climOffsetTitle,
                  style: Theme.of(pContext).textTheme.titleSmall,
                ),
              ),
              HintIcon(text: vTexts.climOffsetHint),
            ],
          ),
          for (final vOffset in vShown)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                vOffset.gap > 0
                    ? vTexts.climOffsetWarm(
                        vOffset.name,
                        vOffset.room,
                        vUnits.delta(vOffset.gap.abs()).replaceFirst('+', ''),
                      )
                    : vTexts.climOffsetCold(
                        vOffset.name,
                        vOffset.room,
                        vUnits.delta(vOffset.gap.abs()).replaceFirst('+', ''),
                      ),
              ),
            ),
        ],
      ),
    );
  }
}
