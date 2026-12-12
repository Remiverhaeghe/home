import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/house_plan.dart';
import '../logic/plan_devices.dart';
import '../state/plan_devices.dart';
import '../state/relay_controller.dart' show PressResult;
import 'debounced_setpoint.dart';
import 'plan_device_marker.dart';
import 'plan_room_dialogs.dart';
import 'units_scope.dart';

/// Commandes d'un appareil : marche et arrêt, consigne, appui d'un relais. Chacune n'apparaît que si
/// [commands] sait l'envoyer. Les feuilles du plan et la fiche d'une pièce s'en servent toutes deux ;
/// [keyPrefix] distingue leurs clés (`plan-device-power`, `room-device-<ref>-power`).
class DeviceControls extends StatelessWidget {
  const DeviceControls({
    super.key,
    required this.info,
    required this.commands,
    this.keyPrefix = 'plan-device',
  });

  final PlanDeviceInfo info;
  final PlanCommands commands;
  final String keyPrefix;

  void _say(BuildContext pContext, String pMessage) => ScaffoldMessenger.of(pContext)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(pMessage)));

  Future<void> _send(BuildContext pContext, Future<bool> Function() pCommand) async {
    // La commande part d'abord : quand on quitte l'écran juste après un appui, le contexte est déjà
    // détruit et ne doit plus servir, sinon la consigne n'est jamais envoyée.
    final vOk = await pCommand();
    if (!vOk && pContext.mounted) {
      _say(pContext, AppLocalizations.of(pContext).acCommandFailed);
    }
  }

  Future<void> _press(BuildContext pContext) async {
    final vTexts = AppLocalizations.of(pContext);
    if (!await confirmDialog(pContext, vTexts.relayConfirmBody(info.name), vTexts.relayConfirmGo)) {
      return;
    }
    final vResult = await commands.press(info);
    if (pContext.mounted) {
      _say(pContext, switch (vResult) {
        PressResult.sent => vTexts.relaySent,
        PressResult.tooSoon => vTexts.relayTooSoon,
        PressResult.failed => vTexts.relayFailed,
        PressResult.readOnly => vTexts.readOnlyRefused,
      });
    }
  }

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (commands.canPower(info))
          SwitchListTile(
            key: Key('$keyPrefix-power'),
            contentPadding: EdgeInsets.zero,
            title: Text(vTexts.housePlanOn),
            value: info.on!,
            onChanged: (pOn) => _send(pContext, () => commands.power(info, on: pOn)),
          ),
        if (commands.canSetpoint(info))
          DebouncedSetpoint(
            value: info.target!,
            step: commands.stepOf(info),
            delay: info.kind == PlanDeviceKind.onecta ? onectaSetpointDelay : setpointDelay,
            onSend: (pValue) => _send(pContext, () => commands.setpoint(info, pValue)),
            builder: (pRow, pShown, pLower, pRaise) => Row(
              children: [
                Expanded(child: Text(vTexts.housePlanTarget(UnitsScope.of(pRow).temp(pShown)))),
                IconButton(
                  key: Key('$keyPrefix-lower'),
                  tooltip: vTexts.housePlanLower,
                  icon: const Icon(Icons.remove),
                  onPressed: pLower,
                ),
                IconButton(
                  key: Key('$keyPrefix-raise'),
                  tooltip: vTexts.housePlanRaise,
                  icon: const Icon(Icons.add),
                  onPressed: pRaise,
                ),
              ],
            ),
          ),
        if (commands.canPress(info))
          FilledButton.tonalIcon(
            key: Key('$keyPrefix-press'),
            icon: Icon(planDeviceIcon(info, info.kind)),
            label: Text(vTexts.relayPress),
            onPressed: () => _press(pContext),
          ),
      ],
    );
  }
}
