import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/house_plan.dart';
import '../logic/plan_devices.dart';
import '../logic/probe_gap.dart';
import '../logic/plan_scenes.dart';
import 'action_label.dart';
import 'dashboard_title.dart';
import 'units_scope.dart';

/// Ce qui chauffe en ce moment : clims et poêle allumés, avec la consigne qu'on règle d'ici.
class DashboardRunningBlock extends StatelessWidget {
  const DashboardRunningBlock({
    super.key,
    required this.infos,
    this.canAdjust,
    this.stepOf,
    this.onSetpoint,
    this.canTurnOn,
    this.onTurnOn,
  });

  final List<PlanDeviceInfo> infos;

  /// Dit si la consigne de l'appareil se règle d'ici ; sans lui, la liste se lit seulement.
  final bool Function(PlanDeviceInfo pInfo)? canAdjust;

  /// Pas d'un appui sur « + » ou « − » ; 0,5 °C par défaut.
  final double Function(PlanDeviceInfo pInfo)? stepOf;

  /// Envoie la nouvelle consigne ; renvoie vrai si l'appareil l'a prise.
  final Future<bool> Function(PlanDeviceInfo pInfo, double pValue)? onSetpoint;

  /// Dit si l'appareil éteint peut être allumé d'ici ; sans lui, les appareils éteints ne sont pas
  /// listés.
  final bool Function(PlanDeviceInfo pInfo)? canTurnOn;

  /// Allume l'appareil et règle sa consigne ; renvoie vrai si tout a été pris.
  final Future<bool> Function(PlanDeviceInfo pInfo, double pValue)? onTurnOn;

  /// Consigne d'un allumage d'un geste : celle de la dernière scène « chaud » du plan.
  static const turnOnSetpoint = 21.0;

  static bool _stopped(PlanDeviceInfo pInfo) =>
      pInfo.on == false &&
      (pInfo.kind == PlanDeviceKind.clim || pInfo.kind == PlanDeviceKind.onecta);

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

  Future<void> _turnOn(BuildContext pContext, AppLocalizations pTexts, PlanDeviceInfo pInfo) async {
    final vMessenger = ScaffoldMessenger.of(pContext);
    if (!await onTurnOn!(pInfo, turnOnSetpoint)) {
      vMessenger.showSnackBar(SnackBar(content: Text(pTexts.dashRunningTurnOnFailed(pInfo.name))));
    }
  }

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vUnits = UnitsScope.of(pContext);
    final vRunning = infos.where(_heats).toList();
    final vGaps = {for (final vGap in probeGaps(infos)) vGap.ref: vGap};
    final vStopped = [
      for (final vInfo in infos)
        if (_stopped(vInfo) && onTurnOn != null && (canTurnOn?.call(vInfo) ?? false)) vInfo,
    ];

    return Card(
      key: const Key('dash-running'),
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            DashboardTitle(icon: Icons.power_settings_new, text: vTexts.dashRunningTitle),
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
                        if (vGaps[vInfo.ref] case final vGap?)
                          Text(
                            vTexts.dashRunningGap(
                              vUnits.temp(vGap.probe),
                              vUnits.temp(vGap.sensor),
                            ),
                            key: Key('dash-running-${vInfo.ref}-gap'),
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
            if (vStopped.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(vTexts.dashRunningStopped, style: Theme.of(pContext).textTheme.titleSmall),
              for (final vInfo in vStopped)
                Row(
                  key: Key('dash-stopped-${vInfo.ref}'),
                  children: [
                    Expanded(child: Text(vInfo.name)),
                    TextButton(
                      key: Key('dash-stopped-${vInfo.ref}-on'),
                      onPressed: () => _turnOn(pContext, vTexts, vInfo),
                      child: ActionLabel(
                        Icons.play_arrow,
                        vTexts.dashRunningTurnOn(vUnits.temp(turnOnSetpoint)),
                      ),
                    ),
                  ],
                ),
            ],
          ],
        ),
      ),
    );
  }
}
