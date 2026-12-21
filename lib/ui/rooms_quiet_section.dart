import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/house.dart';
import '../logic/quiet_rooms.dart';
import '../logic/reading.dart';
import 'dashboard_title.dart';
import 'units_scope.dart';
import 'expandable_text.dart';

/// Pièces calmes : celles dont la courbe reste presque plate depuis plusieurs jours.
class RoomsQuietSection extends StatelessWidget {
  const RoomsQuietSection({
    super.key,
    required this.sensors,
    required this.house,
    required this.now,
  });

  final List<Sensor> sensors;
  final House house;
  final DateTime now;

  @override
  Widget build(BuildContext pContext) {
    final vQuiet = quietRooms(sensors, house, now);
    if (vQuiet.isEmpty) {
      return const SizedBox.shrink();
    }
    final vTexts = AppLocalizations.of(pContext);
    final vUnits = UnitsScope.of(pContext);
    final vTheme = Theme.of(pContext).textTheme;

    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(
        key: const Key('rooms-quiet'),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          DashboardTitle(icon: Icons.bedtime_outlined, text: vTexts.quietRoomsTitle),
          ExpandableText(vTexts.quietRoomsHint, style: vTheme.bodySmall),
          const SizedBox(height: 4),
          for (final vRoom in vQuiet)
            Text(
              vTexts.quietRoomsLine(
                vRoom.room,
                vUnits.delta(vRoom.tempSwing).replaceFirst('+', ''),
                vRoom.humiditySwing.round().toString(),
                vRoom.days,
              ),
            ),
        ],
      ),
    );
  }
}
