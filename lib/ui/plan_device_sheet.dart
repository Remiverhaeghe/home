import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/house_plan.dart';
import '../logic/plan_devices.dart';
import '../state/house_plan_controller.dart';
import '../state/plan_devices.dart';
import '../state/relay_controller.dart' show PressResult;
import 'debounced_setpoint.dart';
import 'onecta_setpoint_row.dart' show onectaSetpointDelay;
import 'plan_room_dialogs.dart';
import 'units_scope.dart';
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

  void _say(BuildContext pContext, String pMessage) => ScaffoldMessenger.of(pContext)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(pMessage)));

  Future<void> _send(BuildContext pContext, Future<bool> Function() pCommand) async {
    final vTexts = AppLocalizations.of(pContext);
    final vOk = await pCommand();
    if (!vOk && pContext.mounted) {
      _say(pContext, vTexts.acCommandFailed);
    }
  }

  Future<void> _press(BuildContext pContext, PlanDeviceInfo pInfo) async {
    final vTexts = AppLocalizations.of(pContext);
    if (!await confirmDialog(
      pContext,
      vTexts.relayConfirmBody(pInfo.name),
      vTexts.relayConfirmGo,
    )) {
      return;
    }
    final vResult = await link!.commands.press(pInfo);
    if (pContext.mounted) {
      _say(
        pContext,
        switch (vResult) {
          PressResult.sent => vTexts.relaySent,
          PressResult.tooSoon => vTexts.relayTooSoon,
          PressResult.failed => vTexts.relayFailed,
          PressResult.readOnly => vTexts.readOnlyRefused,
        },
      );
    }
  }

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
                  if (vCommands!.canPower(vInfo))
                    SwitchListTile(
                      key: const Key('plan-device-power'),
                      contentPadding: EdgeInsets.zero,
                      title: Text(vTexts.housePlanOn),
                      value: vInfo.on!,
                      onChanged: (pOn) => _send(pContext, () => vCommands.power(vInfo, on: pOn)),
                    ),
                  if (vCommands.canSetpoint(vInfo))
                    DebouncedSetpoint(
                      value: vInfo.target!,
                      step: vCommands.stepOf(vInfo),
                      delay: vInfo.kind == PlanDeviceKind.onecta
                          ? onectaSetpointDelay
                          : setpointDelay,
                      onSend: (pValue) =>
                          _send(pContext, () => vCommands.setpoint(vInfo, pValue)),
                      builder: (pRow, pShown, pLower, pRaise) => Row(
                        children: [
                          Expanded(
                            child: Text(
                              vTexts.housePlanTarget(UnitsScope.of(pRow).temp(pShown)),
                            ),
                          ),
                          IconButton(
                            key: const Key('plan-device-lower'),
                            tooltip: vTexts.housePlanLower,
                            icon: const Icon(Icons.remove),
                            onPressed: pLower,
                          ),
                          IconButton(
                            key: const Key('plan-device-raise'),
                            tooltip: vTexts.housePlanRaise,
                            icon: const Icon(Icons.add),
                            onPressed: pRaise,
                          ),
                        ],
                      ),
                    ),
                  if (vCommands.canPress(vInfo))
                    FilledButton.tonalIcon(
                      key: const Key('plan-device-press'),
                      icon: Icon(planDeviceIcon(vInfo, device.kind)),
                      label: Text(vTexts.relayPress),
                      onPressed: () => _press(pContext, vInfo),
                    ),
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
