import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/house_plan.dart';
import '../logic/plan_devices.dart';
import '../logic/plan_scenes.dart';
import 'units_scope.dart';

/// Ce qui chauffe en ce moment : clims et poêle allumés, avec la consigne qu'on règle d'ici.
class DashboardRunningBlock extends StatelessWidget {
  const DashboardRunningBlock({
    super.key,
    required this.infos,
    this.canAdjust,
    this.stepOf,
    this.onSetpoint,
  });

  final List<PlanDeviceInfo> infos;

  /// Dit si la consigne de l'appareil se règle d'ici ; sans lui, la liste se lit seulement.
  final bool Function(PlanDeviceInfo pInfo)? canAdjust;

  /// Pas d'un appui sur « + » ou « − » ; 0,5 °C par défaut.
  final double Function(PlanDeviceInfo pInfo)? stepOf;

  /// Envoie la nouvelle consigne ; renvoie vrai si l'appareil l'a prise.
  final Future<bool> Function(PlanDeviceInfo pInfo, double pValue)? onSetpoint;

  static bool _heats(PlanDeviceInfo pInfo) =>
      pInfo.on == true &&
      (pInfo.kind == PlanDeviceKind.clim ||
          pInfo.kind == PlanDeviceKind.onecta ||
          pInfo.kind == PlanDeviceKind.stove);

  Future<void> _change(
    BuildContext pContext,
    AppLocalizations pTexts,
    PlanDeviceInfo pInfo,
    double pDelta,
  ) async {
    final vTarget =
        ((pInfo.target! + pDelta).clamp(sceneSetpointMin, sceneSetpointMax) * 2).round() / 2;
    final vMessenger = ScaffoldMessenger.of(pContext);
    if (!await onSetpoint!(pInfo, vTarget)) {
      vMessenger.showSnackBar(SnackBar(content: Text(pTexts.dashRunningFailed(pInfo.name))));
    }
  }

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vUnits = UnitsScope.of(pContext);
    final vRunning = infos.where(_heats).toList();

    return Card(
      key: const Key('dash-running'),
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(vTexts.dashRunningTitle, style: Theme.of(pContext).textTheme.titleMedium),
            const SizedBox(height: 8),
            if (vRunning.isEmpty) Text(vTexts.dashRunningNone, key: const Key('dash-running-none')),
            for (final vInfo in vRunning)
              Row(
                key: Key('dash-running-${vInfo.ref}'),
                children: [
                  Icon(
                    vInfo.kind == PlanDeviceKind.stove
                        ? Icons.local_fire_department
                        : Icons.ac_unit,
                    size: 20,
                    color: Theme.of(pContext).colorScheme.primary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(vInfo.name),
                        if (vInfo.temp != null)
                          Text(
                            vTexts.dashRunningRoom(vUnits.temp(vInfo.temp!)),
                            style: Theme.of(pContext).textTheme.bodySmall,
                          ),
                      ],
                    ),
                  ),
                  if (vInfo.target != null && (canAdjust?.call(vInfo) ?? false)) ...[
                    IconButton(
                      key: Key('dash-running-${vInfo.ref}-lower'),
                      tooltip: vTexts.acLower,
                      icon: const Icon(Icons.remove),
                      onPressed: () =>
                          _change(pContext, vTexts, vInfo, -(stepOf?.call(vInfo) ?? 0.5)),
                    ),
                    Text(vUnits.temp(vInfo.target!), key: Key('dash-running-${vInfo.ref}-target')),
                    IconButton(
                      key: Key('dash-running-${vInfo.ref}-raise'),
                      tooltip: vTexts.acRaise,
                      icon: const Icon(Icons.add),
                      onPressed: () => _change(pContext, vTexts, vInfo, stepOf?.call(vInfo) ?? 0.5),
                    ),
                  ] else if (vInfo.target != null)
                    Text(vUnits.temp(vInfo.target!), key: Key('dash-running-${vInfo.ref}-target')),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
