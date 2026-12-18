import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/house_plan.dart';
import '../logic/plan_devices.dart';
import '../logic/probe_gap.dart';
import '../logic/plan_scenes.dart';
import 'dashboard_refresh_button.dart';
import 'dashboard_title.dart';
import 'temp_origin_text.dart';
import 'units_scope.dart';

/// Ce qui chauffe en ce moment : clims et poêle allumés, avec la consigne qu'on règle d'ici, et un
/// interrupteur par clim pour l'allumer ou l'éteindre d'un geste. Chaque température dit d'où elle
/// vient (capteur, sonde de la clim, poêle) et de quand elle date.
class DashboardRunningBlock extends StatelessWidget {
  const DashboardRunningBlock({
    super.key,
    required this.infos,
    this.canAdjust,
    this.stepOf,
    this.onSetpoint,
    this.canPower,
    this.onPower,
    this.onRefresh,
    this.clock = DateTime.now,
  });

  final List<PlanDeviceInfo> infos;

  /// Dit si la consigne de l'appareil se règle d'ici ; sans lui, la liste se lit seulement.
  final bool Function(PlanDeviceInfo pInfo)? canAdjust;

  /// Pas d'un appui sur « + » ou « − » ; 0,5 °C par défaut.
  final double Function(PlanDeviceInfo pInfo)? stepOf;

  /// Envoie la nouvelle consigne ; renvoie vrai si l'appareil l'a prise.
  final Future<bool> Function(PlanDeviceInfo pInfo, double pValue)? onSetpoint;

  /// Dit si la clim s'allume et s'éteint d'ici ; sans lui, pas d'interrupteur et les clims
  /// éteintes ne sont pas listées.
  final bool Function(PlanDeviceInfo pInfo)? canPower;

  /// Allume ou éteint la clim ; renvoie vrai si elle a pris la commande.
  final Future<bool> Function(PlanDeviceInfo pInfo, {required bool on})? onPower;

  /// Heure de référence de l'âge des mesures ; remplacée dans les tests.
  final DateTime Function() clock;

  /// Relit tout de suite les clims, le poêle et les capteurs ; sans lui, pas de bouton.
  final Future<void> Function()? onRefresh;

  static bool _isClim(PlanDeviceInfo pInfo) =>
      pInfo.kind == PlanDeviceKind.clim || pInfo.kind == PlanDeviceKind.onecta;

  static bool _stopped(PlanDeviceInfo pInfo) => pInfo.on == false && _isClim(pInfo);

  bool _switchable(PlanDeviceInfo pInfo) =>
      _isClim(pInfo) && onPower != null && (canPower?.call(pInfo) ?? false);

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

  Future<void> _power(
    BuildContext pContext,
    AppLocalizations pTexts,
    PlanDeviceInfo pInfo, {
    required bool on,
  }) async {
    final vMessenger = ScaffoldMessenger.of(pContext);
    if (!await onPower!(pInfo, on: on)) {
      // Un refus remplace le message précédent au lieu d'attendre derrière lui
      vMessenger.hideCurrentSnackBar();
      vMessenger.showSnackBar(
        SnackBar(
          content: Text(
            on
                ? pTexts.dashRunningTurnOnFailed(pInfo.name)
                : pTexts.dashRunningTurnOffFailed(pInfo.name),
          ),
        ),
      );
    }
  }

  Widget _switch(BuildContext pContext, AppLocalizations pTexts, PlanDeviceInfo pInfo) => Switch(
    key: Key('dash-power-${pInfo.ref}'),
    value: pInfo.on ?? false,
    onChanged: (pOn) => _power(pContext, pTexts, pInfo, on: pOn),
  );

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vUnits = UnitsScope.of(pContext);
    final vRunning = infos.where(_heats).toList();
    final vGaps = {for (final vGap in probeGaps(infos)) vGap.ref: vGap};
    final vNow = clock();
    final vStopped = [
      for (final vInfo in infos)
        if (_stopped(vInfo) && _switchable(vInfo)) vInfo,
    ];

    return Card(
      key: const Key('dash-running'),
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            DashboardTitle(
              icon: Icons.power_settings_new,
              text: vTexts.dashRunningTitle,
              trailing: onRefresh == null
                  ? null
                  : DashboardRefreshButton(
                      onRefresh: onRefresh!,
                      buttonKey: const Key('dash-running-refresh'),
                    ),
            ),
            const SizedBox(height: 8),
            if (vRunning.isEmpty) Text(vTexts.dashRunningNone, key: const Key('dash-running-none')),
            for (final vInfo in vRunning)
              Padding(
                key: Key('dash-running-${vInfo.ref}'),
                padding: const EdgeInsets.only(bottom: 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Le nom a toute la largeur : il tient sur une ligne, les réglages passent dessous
                    Row(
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
                          child: Text(
                            vInfo.name,
                            key: Key('dash-running-${vInfo.ref}-name'),
                            style: Theme.of(pContext).textTheme.titleSmall,
                          ),
                        ),
                        if (_switchable(vInfo)) _switch(pContext, vTexts, vInfo),
                      ],
                    ),
                    Row(
                      children: [
                        const SizedBox(width: 28),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (vInfo.temp != null)
                                TempOriginLine(
                                  key: Key('dash-running-${vInfo.ref}-room'),
                                  info: vInfo,
                                  temp: vUnits.temp(vInfo.temp!),
                                  now: vNow,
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
                            visualDensity: VisualDensity.compact,
                            icon: const Icon(Icons.remove),
                            onPressed: () =>
                                _change(pContext, vTexts, vInfo, -(stepOf?.call(vInfo) ?? 0.5)),
                          ),
                          Text(
                            vUnits.temp(vInfo.target!),
                            key: Key('dash-running-${vInfo.ref}-target'),
                          ),
                          IconButton(
                            key: Key('dash-running-${vInfo.ref}-raise'),
                            tooltip: vTexts.acRaise,
                            visualDensity: VisualDensity.compact,
                            icon: const Icon(Icons.add),
                            onPressed: () =>
                                _change(pContext, vTexts, vInfo, stepOf?.call(vInfo) ?? 0.5),
                          ),
                        ] else if (vInfo.target != null)
                          Text(
                            vUnits.temp(vInfo.target!),
                            key: Key('dash-running-${vInfo.ref}-target'),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            if (vStopped.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(vTexts.dashRunningStopped, style: Theme.of(pContext).textTheme.titleSmall),
              for (final vInfo in vStopped)
                Row(
                  key: Key('dash-stopped-${vInfo.ref}'),
                  children: [
                    Icon(Icons.ac_unit, size: 20, color: Theme.of(pContext).disabledColor),
                    const SizedBox(width: 8),
                    Expanded(child: Text(vInfo.name)),
                    _switch(pContext, vTexts, vInfo),
                  ],
                ),
            ],
          ],
        ),
      ),
    );
  }
}
