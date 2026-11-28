import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/house.dart';
import '../logic/probes.dart';
import 'house_screen.dart' show editPlace, spotName;
import 'units_scope.dart';

/// Les sondes du poêle et des clims : dernière température lue et emplacement (pièce et position),
/// modifiable d'un toucher.
class ProbesSection extends StatelessWidget {
  const ProbesSection({
    super.key,
    required this.names,
    required this.log,
    required this.house,
    required this.onPlace,
  });

  /// Nom affiché de chaque sonde, par identifiant.
  final Map<String, String> names;
  final ProbeLog log;
  final House house;
  final Future<void> Function(String pId, SensorPlace pPlace) onPlace;

  @override
  Widget build(BuildContext pContext) {
    if (names.isEmpty) {
      return const SizedBox.shrink();
    }
    final vTexts = AppLocalizations.of(pContext);
    final vUnits = UnitsScope.of(pContext);

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(vTexts.probesTitle, style: Theme.of(pContext).textTheme.titleMedium),
          Text(vTexts.probesHint, style: Theme.of(pContext).textTheme.bodySmall),
          for (final vEntry in names.entries)
            Builder(
              builder: (pContext) {
                final vPlace = house.placeOf(vEntry.key);
                final vLast = log.lastOf(vEntry.key);

                return ListTile(
                  key: Key('probe-${vEntry.key}'),
                  contentPadding: EdgeInsets.zero,
                  title: Text(vEntry.value),
                  subtitle: Text(
                    [
                      vPlace.room.isEmpty ? vTexts.probesNoRoom : vPlace.room,
                      if (vPlace.spot != null) spotName(vTexts, vPlace.spot!),
                    ].join(' · '),
                  ),
                  trailing: Text(vLast == null ? '–' : vUnits.temp(vLast.temp)),
                  onTap: () async {
                    final vNew = await editPlace(pContext, vPlace);
                    if (vNew != null) {
                      await onPlace(vEntry.key, vNew);
                    }
                  },
                );
              },
            ),
        ],
      ),
    );
  }
}
