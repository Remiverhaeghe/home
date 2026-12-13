import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/reading.dart';
import 'action_label.dart';
import 'debounced_setpoint.dart';
import 'theme.dart';
import 'units_scope.dart';

/// Modes proposés pour toute clim, qu'elle soit sur le réseau de la maison ou dans le compte Onecta.
enum ClimMode { auto, cool, heat, dry, fan }

String climModeLabel(AppLocalizations pTexts, ClimMode pMode) => switch (pMode) {
  ClimMode.auto => pTexts.acModeAuto,
  ClimMode.cool => pTexts.acModeCool,
  ClimMode.heat => pTexts.acModeHeat,
  ClimMode.dry => pTexts.acModeDry,
  ClimMode.fan => pTexts.acModeFan,
};

/// Icône d'un mode, à côté de son nom : le froid, le chaud, l'eau pour le sec, l'air pour la
/// ventilation.
IconData climModeIcon(ClimMode pMode) => switch (pMode) {
  ClimMode.auto => Icons.autorenew,
  ClimMode.cool => Icons.ac_unit,
  ClimMode.heat => Icons.local_fire_department_outlined,
  ClimMode.dry => Icons.water_drop_outlined,
  ClimMode.fan => Icons.air,
};

/// Carte d'une climatisation. Elle ne sait pas d'où vient la clim : [AcCard] et [OnectaClimCard]
/// lui donnent l'état et les commandes, ce qui garde les mêmes contrôles pour les deux sortes.
class ClimCard extends StatelessWidget {
  const ClimCard({
    super.key,
    required this.id,
    required this.name,
    required this.sensors,
    required this.quickSetpoint,
    required this.onPower,
    required this.onMode,
    required this.onSetpoint,
    required this.onQuickOn,
    required this.onLink,
    this.onRemove,
    this.inPlan,
    this.onPlan,
    this.planNeedsSensor = false,
    this.loading = false,
    this.problem,
    this.power = false,
    this.mode,
    this.setpoint,
    this.minSetpoint = 10,
    this.maxSetpoint = 32,
    this.step = 0.5,
    this.indoor,
    this.outdoor,
    this.linkedSensor,
    this.delay,
    this.extra,
  });

  /// Identifiant propre à la clim (adresse ou clé du compte), pour les clés des contrôles.
  final String id;
  final String name;
  final List<Sensor> sensors;

  /// Consigne du bouton « Allumer à … ».
  final double quickSetpoint;

  /// En attente du premier état.
  final bool loading;

  /// Texte quand la clim ne répond pas (injoignable, hors ligne) ; les commandes sont alors cachées.
  final String? problem;
  final bool power;
  final ClimMode? mode;
  final double? setpoint;
  final double minSetpoint;
  final double maxSetpoint;
  final double step;
  final double? indoor;
  final double? outdoor;
  final String? linkedSensor;

  /// Délai avant l'envoi de la consigne ; celui de [DebouncedSetpoint] par défaut.
  final Duration? delay;

  /// Contrôles propres à la source de la clim (ventilation du compte Onecta), sous la consigne.
  final Widget? extra;

  final Future<bool> Function(bool pOn) onPower;
  final Future<bool> Function(ClimMode pMode) onMode;
  final Future<bool> Function(double pValue) onSetpoint;
  final Future<bool> Function() onQuickOn;
  final void Function(String? pSensorName) onLink;

  /// Null pour une clim qu'on ne retire pas d'ici (celles du compte : se déconnecter du compte).
  final Future<void> Function()? onRemove;

  /// Vrai quand la clim a sa pièce dans le plan ; null quand l'écran n'a pas de plan à proposer.
  final bool? inPlan;

  /// Met la clim dans le plan (vrai) ou l'en retire (faux).
  final Future<void> Function(bool pInPlan)? onPlan;

  /// Vrai quand le plan n'agit que si un capteur est relié (clims du réseau de la maison).
  final bool planNeedsSensor;

  Future<void> _run(BuildContext pContext, Future<bool> Function() pSend) async {
    // La commande part d'abord : quand on quitte l'écran juste après un appui, le contexte est déjà
    // détruit et ne doit plus servir, sinon la consigne n'est jamais envoyée.
    final vSent = await pSend();
    if (!vSent && pContext.mounted) {
      final vTexts = AppLocalizations.of(pContext);
      ScaffoldMessenger.of(pContext).showSnackBar(SnackBar(content: Text(vTexts.acCommandFailed)));
    }
  }

  Future<void> _confirmRemove(BuildContext pContext) async {
    final vTexts = AppLocalizations.of(pContext);
    final vOk = await showDialog<bool>(
      context: pContext,
      builder: (pDialog) => AlertDialog(
        content: Text(vTexts.acRemoveConfirm(name)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(pDialog, false),
            child: ActionLabel(Icons.close, vTexts.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(pDialog, true),
            child: ActionLabel(Icons.delete_outline, vTexts.acRemove),
          ),
        ],
      ),
    );
    if (vOk ?? false) {
      await onRemove!();
    }
  }

  Widget _setpointRow(BuildContext pContext, double pValue) {
    final vTexts = AppLocalizations.of(pContext);
    final vTheme = Theme.of(pContext).textTheme;
    final vColors = HomeColors.of(pContext);
    final vUnits = UnitsScope.of(pContext);

    return DebouncedSetpoint(
      value: pValue,
      step: step,
      delay: delay ?? setpointDelay,
      onSend: (pSent) => unawaited(_run(pContext, () => onSetpoint(pSent))),
      builder: (pRow, pShown, pLower, pRaise) => Row(
        children: [
          IconButton(
            key: Key('clim-less-$id'),
            tooltip: vTexts.acLower,
            icon: const Icon(Icons.remove),
            onPressed: pShown - step >= minSetpoint ? pLower : null,
          ),
          Flexible(
            child: Text(
              vTexts.acSetpoint(vUnits.temp(pShown)),
              style: vTheme.titleMedium?.copyWith(color: vColors.temperature),
              textAlign: TextAlign.center,
            ),
          ),
          IconButton(
            key: Key('clim-more-$id'),
            tooltip: vTexts.acRaise,
            icon: const Icon(Icons.add),
            onPressed: pShown + step <= maxSetpoint ? pRaise : null,
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vTheme = Theme.of(pContext).textTheme;
    final vColors = HomeColors.of(pContext);
    final vNumber = NumberFormat('0.0', Localizations.localeOf(pContext).toString());
    final vUnits = UnitsScope.of(pContext);
    final vLinked = sensors.where((pSensor) => pSensor.name == linkedSensor).firstOrNull;
    final vReading = vLinked?.last;

    return Card(
      key: Key('clim-$id'),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text(name, style: vTheme.titleMedium)),
                if (onRemove != null)
                  IconButton(
                    key: Key('clim-remove-$id'),
                    tooltip: vTexts.acRemove,
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () => _confirmRemove(pContext),
                  ),
              ],
            ),
            if (loading)
              const LinearProgressIndicator()
            else if (problem != null)
              Text(problem!, style: TextStyle(color: vColors.warning))
            else ...[
              SwitchListTile(
                key: Key('clim-power-$id'),
                contentPadding: EdgeInsets.zero,
                title: Text(vTexts.acPower),
                value: power,
                onChanged: (pOn) => _run(pContext, () => onPower(pOn)),
              ),
              if (!power)
                Align(
                  alignment: Alignment.centerLeft,
                  child: FilledButton.tonalIcon(
                    key: Key('clim-quick-$id'),
                    icon: const Icon(Icons.bolt),
                    label: Text(vTexts.onectaQuickOn(vUnits.tempCompact(quickSetpoint))),
                    onPressed: () => _run(pContext, onQuickOn),
                  ),
                ),
              Wrap(
                spacing: 8,
                children: [
                  for (final vMode in ClimMode.values)
                    ChoiceChip(
                      key: Key('clim-mode-${vMode.name}-$id'),
                      avatar: Icon(climModeIcon(vMode), size: 18),
                      showCheckmark: false,
                      label: Text(climModeLabel(vTexts, vMode)),
                      selected: mode == vMode,
                      onSelected: mode == vMode ? null : (_) => _run(pContext, () => onMode(vMode)),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              if (setpoint == null)
                Text(vTexts.acNoSetpoint)
              else
                _setpointRow(pContext, setpoint!),
              if (indoor != null) Text(vTexts.acIndoor(vUnits.temp(indoor!))),
              if (outdoor != null) Text(vTexts.acOutdoor(vUnits.temp(outdoor!))),
              ?extra,
            ],
            const SizedBox(height: 8),
            Text(vTexts.acSensor),
            DropdownButton<String?>(
              key: Key('clim-sensor-$id'),
              isExpanded: true,
              value: vLinked?.name,
              items: [
                DropdownMenuItem<String?>(
                  value: null,
                  child: Text(vTexts.acSensorNone, overflow: TextOverflow.ellipsis),
                ),
                for (final vSensor in sensors)
                  DropdownMenuItem<String?>(
                    value: vSensor.name,
                    child: Text(vSensor.title, overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged: onLink,
            ),
            if (onPlan != null)
              SwitchListTile(
                key: Key('clim-plan-$id'),
                contentPadding: EdgeInsets.zero,
                title: Text(vTexts.acPlan),
                subtitle: Text(
                  inPlan != true
                      ? vTexts.acPlanOff
                      : planNeedsSensor && vLinked == null
                      ? vTexts.acPlanNoSensor
                      : vTexts.acPlanOn,
                ),
                value: inPlan ?? false,
                onChanged: (pValue) => unawaited(onPlan!(pValue)),
              ),
            if (vReading != null)
              Text(
                vTexts.acSensorReading(
                  vUnits.temp(vReading.temp),
                  vNumber.format(vReading.humidity),
                ),
                style: vTheme.bodySmall,
              ),
          ],
        ),
      ),
    );
  }
}
