import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/house_plan.dart' show PlanDeviceKind;
import '../logic/plan_devices.dart';
import '../state/plan_devices.dart';
import 'debounced_setpoint.dart';
import 'onecta_setpoint_row.dart' show onectaSetpointDelay;
import 'units_scope.dart';

/// Commandes d'un groupe d'appareils (une pièce ou une zone) : tout éteindre, tout allumer et une
/// consigne commune aux clims. Les boutons Velux et garage n'en font jamais partie : leur appui est
/// confirmé un par un.
class PlanGroupControls extends StatelessWidget {
  const PlanGroupControls({super.key, required this.infos, required this.commands});

  final List<PlanDeviceInfo> infos;
  final PlanCommands commands;

  /// Lance un ordre de groupe, puis signale les appareils qui n'ont pas répondu.
  Future<void> _run(BuildContext pContext, Future<int> Function() pCommand) async {
    final vFailed = await pCommand();
    if (vFailed > 0 && pContext.mounted) {
      ScaffoldMessenger.of(pContext)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(pContext).housePlanGroupFailed(vFailed))),
        );
    }
  }

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vClims = [
      for (final vInfo in climsOf(infos))
        if (commands.canPower(vInfo)) vInfo,
    ];
    final vStoppable = [
      for (final vInfo in runningHeaters(infos))
        if (commands.canPower(vInfo)) vInfo,
    ];
    if (vClims.isEmpty && vStoppable.isEmpty) {
      return const SizedBox.shrink();
    }
    final vShared = averageTarget(vClims);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          children: [
            if (vClims.isNotEmpty)
              FilledButton.tonalIcon(
                key: const Key('plan-group-on'),
                icon: const Icon(Icons.power_settings_new),
                label: Text(vTexts.housePlanAllOn),
                onPressed: () => _run(pContext, () => commands.powerAll(vClims, on: true)),
              ),
            if (vStoppable.isNotEmpty)
              OutlinedButton.icon(
                key: const Key('plan-group-off'),
                icon: const Icon(Icons.power_off_outlined),
                label: Text(vTexts.housePlanAllOff),
                onPressed: () => _run(pContext, () => commands.powerAll(vStoppable, on: false)),
              ),
          ],
        ),
        if (vShared != null)
          DebouncedSetpoint(
            value: vShared,
            delay: vClims.any((pInfo) => pInfo.kind == PlanDeviceKind.onecta)
                ? onectaSetpointDelay
                : setpointDelay,
            onSend: (pValue) => _run(pContext, () => commands.setpointAll(vClims, pValue)),
            builder: (pRow, pShown, pLower, pRaise) => Row(
              children: [
                Expanded(
                  child: Text(
                    '${vTexts.housePlanGroupTarget} : ${UnitsScope.of(pRow).temp(pShown)}',
                  ),
                ),
                IconButton(
                  key: const Key('plan-group-lower'),
                  tooltip: vTexts.housePlanLower,
                  icon: const Icon(Icons.remove),
                  onPressed: pLower,
                ),
                IconButton(
                  key: const Key('plan-group-raise'),
                  tooltip: vTexts.housePlanRaise,
                  icon: const Icon(Icons.add),
                  onPressed: pRaise,
                ),
              ],
            ),
          ),
      ],
    );
  }
}
