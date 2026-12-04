import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/house_plan.dart';
import '../logic/plan_devices.dart';
import '../state/house_plan_controller.dart';
import 'plan_device_marker.dart';

/// Feuille d'un appareil posé : son nom, son état et le retrait du plan.
Future<void> showDeviceSheet(
  BuildContext pContext,
  HousePlanController pController,
  PlacedDevice pDevice,
  PlanDeviceInfo? pInfo,
) => showModalBottomSheet<void>(
  context: pContext,
  builder: (pSheet) {
    final vTexts = AppLocalizations.of(pSheet);

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(pInfo?.name ?? pDevice.ref, style: Theme.of(pSheet).textTheme.titleLarge),
            if (pInfo != null) ...[
              Text(planKindName(vTexts, pInfo)),
              const SizedBox(height: 4),
              Text(planDeviceLine(pSheet, pInfo)),
            ] else
              Text(vTexts.housePlanDeviceGone),
            const SizedBox(height: 8),
            TextButton.icon(
              key: const Key('plan-device-remove'),
              icon: const Icon(Icons.delete_outline),
              label: Text(vTexts.housePlanRemoveDevice),
              onPressed: () async {
                await pController.removeDevice(pDevice.kind, pDevice.ref);
                if (pSheet.mounted) {
                  Navigator.pop(pSheet);
                }
              },
            ),
          ],
        ),
      ),
    );
  },
);

/// Choix d'un appareil pas encore posé ; null si on renonce.
Future<PlanDeviceInfo?> chooseDevice(BuildContext pContext, List<PlanDeviceInfo> pInfos) =>
    showModalBottomSheet<PlanDeviceInfo>(
      context: pContext,
      builder: (pSheet) {
        final vTexts = AppLocalizations.of(pSheet);

        return SafeArea(
          child: pInfos.isEmpty
              ? Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(vTexts.housePlanNoDevice),
                )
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
