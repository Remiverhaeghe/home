import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/house.dart';
import '../logic/plan_devices.dart';
import '../logic/reading.dart';
import '../logic/room_sheet.dart';
import '../state/plan_devices.dart';
import '../logic/room_link.dart';
import 'dashboard_title.dart';
import 'device_controls.dart';
import 'plan_device_marker.dart';
import 'room_icons_scope.dart';
import 'units_scope.dart';

/// Favoris de l'accueil : les appareils épinglés avec leurs commandes, les pièces épinglées avec
/// leur température, un toucher ouvrant la fiche. Un favori dont la source a disparu (clim retirée,
/// pièce renommée) est passé sous silence.
class DashboardFavoritesBlock extends StatelessWidget {
  const DashboardFavoritesBlock({
    super.key,
    required this.favorites,
    required this.infos,
    required this.commands,
    required this.sensors,
    required this.house,
    required this.now,
    this.links,
  });

  /// Clés épinglées (voir `roomFavorite` et `deviceFavorite`).
  final List<String> favorites;
  final List<PlanDeviceInfo> infos;
  final PlanCommands commands;
  final List<Sensor> sensors;
  final House house;
  final DateTime now;

  /// Pièce demandée depuis l'accueil, ouverte par l'écran des capteurs.
  final ValueNotifier<RoomRequest?>? links;

  PlanDeviceInfo? _device(String pKey) {
    final vParts = pKey.split(':');
    if (vParts.length < 3 || vParts.first != 'appareil') {
      return null;
    }
    final vRef = vParts.sublist(2).join(':');
    for (final vInfo in infos) {
      if (vInfo.kind.name == vParts[1] && vInfo.ref == vRef) {
        return vInfo;
      }
    }

    return null;
  }

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vUnits = UnitsScope.of(pContext);
    final vTiles = <Widget>[];
    for (final vKey in favorites) {
      final vInfo = _device(vKey);
      if (vInfo != null) {
        vTiles.add(
          Card(
            key: Key('dash-favorite-$vKey'),
            margin: const EdgeInsets.only(bottom: 8),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(planDeviceIcon(vInfo, vInfo.kind)),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(vInfo.name, style: Theme.of(pContext).textTheme.titleSmall),
                      ),
                    ],
                  ),
                  Text(planDeviceLine(pContext, vInfo)),
                  DeviceControls(
                    info: vInfo,
                    commands: commands,
                    keyPrefix: 'dash-favorite-${vInfo.ref}',
                  ),
                ],
              ),
            ),
          ),
        );
      } else if (vKey.startsWith('piece:')) {
        final vRoom = vKey.substring('piece:'.length);
        final vSheet = roomSheet(vRoom, sensors, house, const [], now);
        if (vSheet == null) {
          continue;
        }
        vTiles.add(
          Card(
            key: Key('dash-favorite-$vKey'),
            margin: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              leading: RoomIcon(vRoom),
              title: Text(vRoom),
              subtitle: vSheet.temp == null ? null : Text(vUnits.temp(vSheet.temp!)),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => links?.value = RoomRequest(vRoom),
            ),
          ),
        );
      }
    }
    if (vTiles.isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      key: const Key('dash-favorites'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DashboardTitle(icon: Icons.star_outline, text: vTexts.dashFavoritesTitle),
        ...vTiles,
      ],
    );
  }
}
