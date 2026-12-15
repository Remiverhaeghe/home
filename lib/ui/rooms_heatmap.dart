import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/rooms.dart';
import 'house_screen.dart' show floorName;
import 'dashboard_title.dart';
import 'units_scope.dart';

/// Carte thermique des pièces : une tuile par pièce, groupées par niveau, colorées de bleu (frais)
/// à ambre (chaud) selon la température du moment.
class RoomsHeatMap extends StatelessWidget {
  const RoomsHeatMap({super.key, required this.rooms});

  final List<RoomStatus> rooms;

  @override
  Widget build(BuildContext pContext) {
    if (rooms.isEmpty) {
      return const SizedBox.shrink();
    }
    final vTexts = AppLocalizations.of(pContext);
    final vUnits = UnitsScope.of(pContext);
    final vFloors = <int?, List<RoomStatus>>{};
    for (final vRoom in rooms) {
      vFloors.putIfAbsent(vRoom.floor, () => []).add(vRoom);
    }
    final vOrder = vFloors.keys.toList()..sort((pA, pB) => (pB ?? -99).compareTo(pA ?? -99));

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          DashboardTitle(icon: Icons.map_outlined, text: vTexts.heatMapTitle),
          const SizedBox(height: 8),
          for (final vFloor in vOrder) ...[
            if (vFloor != null)
              Text(floorName(vTexts, vFloor), style: Theme.of(pContext).textTheme.bodySmall),
            const SizedBox(height: 4),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final vRoom in vFloors[vFloor]!)
                  _Tile(name: vRoom.room, temp: vUnits.temp(vRoom.temp), celsius: vRoom.temp),
              ],
            ),
            const SizedBox(height: 8),
          ],
        ],
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({required this.name, required this.temp, required this.celsius});

  final String name;
  final String temp;
  final double celsius;

  @override
  Widget build(BuildContext pContext) {
    final vColor = heatColor(celsius);
    // Texte noir sur fond clair, blanc sur fond sombre, d'après la luminance du fond
    final vFill = Color.fromARGB(255, vColor.red, vColor.green, vColor.blue);
    final vText = vFill.computeLuminance() > 0.4 ? Colors.black : Colors.white;

    return Container(
      key: Key('heat-$name'),
      width: 104,
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(color: vFill, borderRadius: BorderRadius.circular(8)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            name,
            style: TextStyle(color: vText),
            overflow: TextOverflow.ellipsis,
          ),
          Text(
            temp,
            style: TextStyle(color: vText, fontWeight: FontWeight.bold, fontSize: 18),
          ),
        ],
      ),
    );
  }
}
