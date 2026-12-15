import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/house.dart';
import '../logic/insights.dart';
import '../logic/reading.dart';
import 'dashboard_title.dart';
import 'room_icons_scope.dart';
import 'units_scope.dart';

/// Les pièces qui perdent la chaleur le plus vite, d'après la vitesse de refroidissement de leurs
/// capteurs. N'apparaît qu'avec au moins deux pièces mesurées : un classement d'une seule ligne ne
/// compare rien.
class RoomsLeakSection extends StatelessWidget {
  const RoomsLeakSection({super.key, required this.sensors, required this.house});

  final List<Sensor> sensors;
  final House house;

  @override
  Widget build(BuildContext pContext) {
    final vRooms = <String, List<Reading>>{};
    for (final vSensor in sensors) {
      final vPlace = house.placeOf(vSensor.name);
      final vRoom = vPlace.room.trim();
      if (!vPlace.outdoor && vRoom.isNotEmpty) {
        vRooms.putIfAbsent(vRoom, () => []).addAll(vSensor.readings);
      }
    }
    for (final vReadings in vRooms.values) {
      vReadings.sort((pA, pB) => pA.at.compareTo(pB.at));
    }
    final vRanking = coolingRanking(vRooms);
    if (vRanking.length < 2) {
      return const SizedBox.shrink();
    }
    final vTexts = AppLocalizations.of(pContext);
    final vUnits = UnitsScope.of(pContext);

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          DashboardTitle(icon: Icons.trending_down, text: vTexts.roomsLeakTitle),
          for (final vEntry in vRanking.take(3))
            Row(
              children: [
                RoomIcon(vEntry.room, size: 16),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(vTexts.roomsLeakLine(vEntry.room, vUnits.delta(-vEntry.rate))),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
