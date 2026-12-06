import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/house_plan.dart';
import '../logic/plan_devices.dart';
import '../state/house_plan_controller.dart';
import '../state/plan_devices.dart';
import 'device_controls.dart';
import 'plan_device_marker.dart';

/// Feuille d'un appareil posé : son état en direct, ses réglages et le retrait du plan.
Future<void> showDeviceSheet(
  BuildContext pContext,
  HousePlanController pController,
  PlacedDevice pDevice,
  PlanDevicesLink? pLink,
) => showModalBottomSheet<void>(
  context: pContext,
  isScrollControlled: true,
  builder: (_) => _DeviceSheet(controller: pController, device: pDevice, link: pLink),
);

class _DeviceSheet extends StatelessWidget {
  const _DeviceSheet({required this.controller, required this.device, required this.link});

  final HousePlanController controller;
  final PlacedDevice device;
  final PlanDevicesLink? link;

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        child: ListenableBuilder(
          listenable: Listenable.merge([controller, ?link?.live]),
          builder: (pContext, _) {
            final vInfo = link == null ? null : infoOf(link!.infos(), device);
            final vCommands = link?.commands;

            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(vInfo?.name ?? device.ref, style: Theme.of(pContext).textTheme.titleLarge),
                if (vInfo != null) ...[
                  Text(planKindName(vTexts, vInfo)),
                  const SizedBox(height: 4),
                  Text(planDeviceLine(pContext, vInfo)),
                  DeviceControls(info: vInfo, commands: vCommands!),
                ] else
                  Text(vTexts.housePlanDeviceGone),
                const SizedBox(height: 8),
                TextButton.icon(
                  key: const Key('plan-device-remove'),
                  icon: const Icon(Icons.delete_outline),
                  label: Text(vTexts.housePlanRemoveDevice),
                  onPressed: () async {
                    await controller.removeDevice(device.kind, device.ref);
                    if (pContext.mounted) {
                      Navigator.pop(pContext);
                    }
                  },
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Choix d'un appareil pas encore posé ; null si on renonce.
Future<PlanDeviceInfo?> chooseDevice(BuildContext pContext, List<PlanDeviceInfo> pInfos) =>
    showModalBottomSheet<PlanDeviceInfo>(
      context: pContext,
      builder: (pSheet) {
        final vTexts = AppLocalizations.of(pSheet);

        return SafeArea(
          child: pInfos.isEmpty
              ? Padding(padding: const EdgeInsets.all(24), child: Text(vTexts.housePlanNoDevice))
              : ListView(
                  shrinkWrap: true,
                  children: [
                    for (final vInfo in pInfos)
                      ListTile(
                        key: Key('plan-pick-${vInfo.kind.name}-${vInfo.ref}'),
                        leading: Icon(planDeviceIcon(vInfo, vInfo.kind)),
                        title: Text(vInfo.name),
                        subtitle: Text(planKindName(vTexts, vInfo)),
                        onTap: () => Navigator.pop(pSheet, vInfo),
                      ),
                  ],
                ),
        );
      },
    );
