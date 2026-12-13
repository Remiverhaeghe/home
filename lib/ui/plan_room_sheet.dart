import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/house_plan.dart';
import '../logic/plan_devices.dart';
import '../state/plan_devices.dart';
import '../state/house_plan_controller.dart';
import 'plan_ceiling_dialog.dart';
import 'plan_device_marker.dart';
import 'plan_device_sheet.dart';
import 'plan_group_controls.dart';
import 'plan_item_sheet.dart';
import 'plan_scenes_row.dart';
import 'plan_zone_sheet.dart';
import 'plan_room_dialogs.dart';
import 'room_icons_scope.dart';

/// Feuille d'une pièce : nom, surface, zones, suppression.
Future<void> showRoomSheet(
  BuildContext pContext,
  HousePlanController pController,
  String pRoom, {
  PlanDevicesLink? link,
}) => showModalBottomSheet<void>(
  context: pContext,
  isScrollControlled: true,
  builder: (_) => _RoomSheet(controller: pController, room: pRoom, link: link),
);

class _RoomSheet extends StatelessWidget {
  const _RoomSheet({required this.controller, required this.room, this.link});

  final HousePlanController controller;
  final String room;
  final PlanDevicesLink? link;

  /// Pose d'un coup les appareils que l'appli range déjà dans cette pièce.
  Future<void> _placeKnown(BuildContext pContext, PlanRoom pRoom) async {
    for (final vInfo in unplacedFor(controller.plan, link?.infos() ?? const [], pRoom.name)) {
      final vSpot = devicePoint(controller.plan, pRoom);
      await controller.placeDevice(
        vInfo.kind,
        vInfo.ref,
        floor: pRoom.floor,
        x: vSpot.x,
        y: vSpot.y,
      );
    }
  }

  Future<void> _place(BuildContext pContext, PlanRoom pRoom) async {
    final vInfo = await chooseDevice(
      pContext,
      unplacedDevices(controller.plan, link?.infos() ?? const []),
    );
    if (vInfo == null) {
      return;
    }
    final vSpot = devicePoint(controller.plan, pRoom);
    final vProblem = await controller.placeDevice(
      vInfo.kind,
      vInfo.ref,
      floor: pRoom.floor,
      x: vSpot.x,
      y: vSpot.y,
    );
    if (pContext.mounted) {
      _say(pContext, vProblem);
    }
  }

  /// Description de chaque appareil posé dont la source existe encore.
  List<PlanDeviceInfo> _infosOf(List<PlacedDevice> pDevices) {
    final vInfos = link?.infos() ?? const <PlanDeviceInfo>[];

    return [
      for (final vDevice in pDevices)
        if (infoOf(vInfos, vDevice) case final PlanDeviceInfo vInfo) vInfo,
    ];
  }

  Widget _deviceTile(BuildContext pContext, PlacedDevice pDevice) {
    final vInfo = infoOf(link?.infos() ?? const [], pDevice);

    return ListTile(
      key: Key('plan-room-device-${pDevice.kind.name}-${pDevice.ref}'),
      contentPadding: EdgeInsets.zero,
      leading: Icon(planDeviceIcon(vInfo, pDevice.kind)),
      title: Text(vInfo?.name ?? pDevice.ref),
      subtitle: vInfo == null ? null : Text(planDeviceLine(pContext, vInfo)),
      onTap: () => showDeviceSheet(pContext, controller, pDevice, link),
    );
  }

  void _say(BuildContext pContext, PlanProblem? pProblem) {
    if (pProblem != null) {
      ScaffoldMessenger.of(pContext)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text(planProblemText(AppLocalizations.of(pContext), pProblem))),
        );
    }
  }

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);

    return ListenableBuilder(
      listenable: Listenable.merge([controller, ?link?.live]),
      builder: (pContext, _) {
        final vRoom = controller.plan.roomNamed(room);
        if (vRoom == null) {
          return const SizedBox.shrink();
        }

        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    RoomIcon(vRoom.name, size: 26),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(vRoom.name, style: Theme.of(pContext).textTheme.titleLarge),
                    ),
                  ],
                ),
                Text(vTexts.housePlanArea(vRoom.area.toStringAsFixed(1))),
                ListTile(
                  key: const Key('plan-ceiling'),
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.height),
                  title: Text(vTexts.housePlanCeiling),
                  subtitle: Text(ceilingText(pContext, vRoom.ceiling)),
                  onTap: () async {
                    final vChoice = await showCeilingDialog(pContext, vRoom.ceiling);
                    if (vChoice != null) {
                      await controller.setCeiling(room, vChoice.ceiling);
                    }
                  },
                ),
                const SizedBox(height: 8),
                Text(vTexts.housePlanZones, style: Theme.of(pContext).textTheme.titleSmall),
                for (var vIndex = 0; vIndex < vRoom.zones.length; vIndex++)
                  ListTile(
                    key: Key('plan-zone-row-$vIndex'),
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      vRoom.zones[vIndex].name.isEmpty
                          ? vTexts.housePlanZoneDefault(vIndex + 1)
                          : vRoom.zones[vIndex].name,
                    ),
                    subtitle: Text(
                      vTexts.housePlanZoneSize(
                        metersText(pContext, vRoom.zones[vIndex].width),
                        metersText(pContext, vRoom.zones[vIndex].depth),
                      ),
                    ),
                    onTap: () async {
                      final vZone = vRoom.zones[vIndex];
                      final vChoice = await showZoneDialog(
                        pContext,
                        name: vZone.name,
                        width: vZone.width,
                        depth: vZone.depth,
                      );
                      if (vChoice == null) {
                        return;
                      }
                      await controller.renameZone(room, vIndex, vChoice.name);
                      final vProblem = await controller.resizeZone(
                        room,
                        vIndex,
                        vChoice.width,
                        vChoice.depth,
                      );
                      if (pContext.mounted) {
                        _say(pContext, vProblem);
                      }
                    },
                    trailing: vRoom.zones.length > 1
                        ? Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (link != null)
                                IconButton(
                                  key: Key('plan-zone-control-$vIndex'),
                                  tooltip: vTexts.housePlanGroupZone,
                                  icon: const Icon(Icons.tune),
                                  onPressed: () =>
                                      showZoneSheet(pContext, controller, room, vIndex, link!),
                                ),
                              IconButton(
                                key: Key('plan-zone-delete-$vIndex'),
                                tooltip: vTexts.housePlanDeleteZone,
                                icon: const Icon(Icons.delete_outline),
                                onPressed: () async {
                                  final vProblem = await controller.removeZone(room, vIndex);
                                  if (pContext.mounted) {
                                    _say(pContext, vProblem);
                                  }
                                },
                              ),
                            ],
                          )
                        : null,
                  ),
                TextButton.icon(
                  key: const Key('plan-add-zone'),
                  icon: const Icon(Icons.add),
                  label: Text(vTexts.housePlanAddZone),
                  onPressed: () async {
                    final vChoice = await showZoneDialog(pContext);
                    if (vChoice == null) {
                      return;
                    }
                    final vProblem = await controller.addZone(
                      room,
                      zoneName: vChoice.name,
                      width: vChoice.width,
                      depth: vChoice.depth,
                    );
                    if (pContext.mounted) {
                      _say(pContext, vProblem);
                    }
                  },
                ),
                const Divider(),
                Text(vTexts.housePlanDevices, style: Theme.of(pContext).textTheme.titleSmall),
                if (link != null) ...[
                  PlanGroupControls(
                    infos: _infosOf(controller.plan.devicesIn(room)),
                    commands: link!.commands,
                  ),
                  PlanScenesRow(
                    controller: controller,
                    room: vRoom,
                    infos: _infosOf(controller.plan.devicesIn(room)),
                    commands: link!.commands,
                  ),
                ],
                for (final vDevice in controller.plan.devicesIn(room))
                  _deviceTile(pContext, vDevice),
                if (unplacedFor(controller.plan, link?.infos() ?? const [], room).isNotEmpty)
                  TextButton.icon(
                    key: const Key('plan-place-room-devices'),
                    icon: const Icon(Icons.auto_fix_high),
                    label: Text(
                      vTexts.housePlanPlaceKnown(
                        unplacedFor(controller.plan, link?.infos() ?? const [], room).length,
                      ),
                    ),
                    onPressed: () => _placeKnown(pContext, vRoom),
                  ),
                TextButton.icon(
                  key: const Key('plan-add-item-room'),
                  icon: const Icon(Icons.chair_outlined),
                  label: Text(vTexts.housePlanAddItem),
                  onPressed: () async {
                    final vKind = await chooseItemKind(pContext);
                    if (vKind == null) {
                      return;
                    }
                    final vProblem = await controller.addItem(
                      vKind,
                      floor: vRoom.floor,
                      room: room,
                    );
                    if (pContext.mounted) {
                      _say(pContext, vProblem);
                    }
                  },
                ),
                TextButton.icon(
                  key: const Key('plan-place-device'),
                  icon: const Icon(Icons.add_location_alt_outlined),
                  label: Text(vTexts.housePlanPlaceDevice),
                  onPressed: () => _place(pContext, vRoom),
                ),
                const Divider(),
                Row(
                  children: [
                    TextButton.icon(
                      key: const Key('plan-rename'),
                      icon: const Icon(Icons.edit_outlined),
                      label: Text(vTexts.housePlanRename),
                      onPressed: () async {
                        final vName = await showNameDialog(pContext, room);
                        if (vName == null) {
                          return;
                        }
                        final vProblem = await controller.renameRoom(room, vName);
                        if (!pContext.mounted) {
                          return;
                        }
                        _say(pContext, vProblem);
                        if (vProblem == null) {
                          Navigator.pop(pContext);
                        }
                      },
                    ),
                    TextButton.icon(
                      key: const Key('plan-delete-room'),
                      icon: const Icon(Icons.delete_outline),
                      label: Text(vTexts.housePlanDeleteRoom),
                      onPressed: () async {
                        if (!await confirmDialog(
                          pContext,
                          vTexts.housePlanDeleteRoomConfirm(room),
                          vTexts.housePlanDeleteRoom,
                        )) {
                          return;
                        }
                        await controller.removeRoom(room);
                        if (pContext.mounted) {
                          Navigator.pop(pContext);
                        }
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
