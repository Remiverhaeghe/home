import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/plan_devices.dart';
import '../state/house_plan_controller.dart';
import '../state/plan_devices.dart';
import 'plan_device_marker.dart';
import 'plan_device_sheet.dart';
import 'plan_group_controls.dart';
import 'room_icons_scope.dart';

/// Feuille d'une zone d'une pièce : les appareils qui s'y trouvent et leurs commandes de groupe.
Future<void> showZoneSheet(
  BuildContext pContext,
  HousePlanController pController,
  String pRoom,
  int pIndex,
  PlanDevicesLink pLink,
) => showModalBottomSheet<void>(
  context: pContext,
  isScrollControlled: true,
  builder: (_) => _ZoneSheet(controller: pController, room: pRoom, index: pIndex, link: pLink),
);

class _ZoneSheet extends StatelessWidget {
  const _ZoneSheet({
    required this.controller,
    required this.room,
    required this.index,
    required this.link,
  });

  final HousePlanController controller;
  final String room;
  final int index;
  final PlanDevicesLink link;

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);

    return ListenableBuilder(
      listenable: Listenable.merge([controller, ?link.live]),
      builder: (pContext, _) {
        final vRoom = controller.plan.roomNamed(room);
        if (vRoom == null || index >= vRoom.zones.length) {
          return const SizedBox.shrink();
        }
        final vZone = vRoom.zones[index];
        final vDevices = controller.plan.devicesIn(room, zone: vZone);
        final vInfos = link.infos();

        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  vZone.name.isEmpty ? vTexts.housePlanZoneDefault(index + 1) : vZone.name,
                  style: Theme.of(pContext).textTheme.titleLarge,
                ),
                Row(
                  children: [
                    RoomIcon(vRoom.name, size: 18),
                    const SizedBox(width: 6),
                    Expanded(child: Text(vRoom.name)),
                  ],
                ),
                const SizedBox(height: 8),
                PlanGroupControls(
                  infos: [
                    for (final vDevice in vDevices)
                      if (infoOf(vInfos, vDevice) case final PlanDeviceInfo vInfo) vInfo,
                  ],
                  commands: link.commands,
                ),
                for (final vDevice in vDevices)
                  ListTile(
                    key: Key('plan-zone-device-${vDevice.kind.name}-${vDevice.ref}'),
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(planDeviceIcon(infoOf(vInfos, vDevice), vDevice.kind)),
                    title: Text(infoOf(vInfos, vDevice)?.name ?? vDevice.ref),
                    subtitle: infoOf(vInfos, vDevice) == null
                        ? null
                        : Text(planDeviceLine(pContext, infoOf(vInfos, vDevice)!)),
                    onTap: () => showDeviceSheet(pContext, controller, vDevice, link),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}
