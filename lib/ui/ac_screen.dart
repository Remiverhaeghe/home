import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/ac_units.dart';
import '../logic/daikin.dart';
import '../state/ac_controller.dart';
import '../state/onecta_controller.dart';
import '../state/sensors_controller.dart';
import 'onecta_clim_tile.dart';
import 'onecta_screen.dart';
import 'theme.dart';
import 'units_scope.dart';

/// Climatisations Daikin de la maison : état, commandes, et lien avec le capteur de la pièce.
class AcScreen extends StatefulWidget {
  const AcScreen({super.key, required this.controller, required this.sensors, this.onecta});

  final AcController controller;
  final SensorsController sensors;

  /// Compte Daikin Onecta : ses clims s'affichent à la suite de celles du réseau de la maison, et
  /// « Ajouter » propose de le connecter.
  final OnectaController? onecta;

  @override
  State<AcScreen> createState() => _AcScreenState();
}

class _AcScreenState extends State<AcScreen> {
  bool _searching = false;

  @override
  void initState() {
    super.initState();
    unawaited(widget.controller.refresh());
    unawaited(widget.onecta?.refreshClims());
  }

  void _say(String pMessage) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(pMessage)));

  String _problemText(AppLocalizations pTexts, AddProblem pProblem) => switch (pProblem) {
    AddProblem.notPrivate => pTexts.acAddProblemNotPrivate,
    AddProblem.alreadyKnown => pTexts.acAddProblemKnown,
    AddProblem.unreachable => pTexts.acAddProblemUnreachable,
  };

  Future<void> _add(String pHost, {String? pName}) async {
    final vTexts = AppLocalizations.of(context);
    final vProblem = await widget.controller.add(pHost, pName: pName);
    if (vProblem != null && mounted) {
      _say(_problemText(vTexts, vProblem));
    }
  }

  Future<void> _openOnecta() => Navigator.of(
    context,
  ).push<void>(MaterialPageRoute(builder: (_) => OnectaScreen(controller: widget.onecta!)));

  /// Ajouter une clim : par son adresse sur le réseau de la maison, ou par le compte Daikin.
  Future<void> _addChoice() async {
    if (widget.onecta == null) {
      await _askAddress();
      return;
    }
    final vTexts = AppLocalizations.of(context);
    final vByAccount = await showModalBottomSheet<bool>(
      context: context,
      builder: (pSheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              key: const Key('ac-add-address'),
              leading: const Icon(Icons.wifi),
              title: Text(vTexts.acAddByAddress),
              subtitle: Text(vTexts.acAddByAddressHint),
              onTap: () => Navigator.pop(pSheet, false),
            ),
            ListTile(
              key: const Key('ac-add-account'),
              leading: const Icon(Icons.cloud_outlined),
              title: Text(vTexts.acAddByAccount),
              subtitle: Text(vTexts.acAddByAccountHint),
              onTap: () => Navigator.pop(pSheet, true),
            ),
          ],
        ),
      ),
    );
    if (vByAccount == null || !mounted) {
      return;
    }
    await (vByAccount ? _openOnecta() : _askAddress());
  }

  /// Clims du compte Onecta, à la suite de celles du réseau de la maison.
  List<Widget> _cloud(AppLocalizations pTexts) {
    final vOnecta = widget.onecta!;

    return [
      const SizedBox(height: 8),
      Text(pTexts.acCloudTitle, style: Theme.of(context).textTheme.titleMedium),
      const SizedBox(height: 4),
      if (!vOnecta.connected)
        Text(pTexts.acCloudHint)
      else if (vOnecta.clims.isEmpty)
        Text(pTexts.onectaNoClims),
      for (final vClim in vOnecta.clims) OnectaClimTile(clim: vClim, controller: vOnecta),
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          key: const Key('ac-cloud-manage'),
          onPressed: _openOnecta,
          icon: const Icon(Icons.cloud_outlined),
          label: Text(pTexts.onectaOpen),
        ),
      ),
    ];
  }

  Future<void> _askAddress() async {
    final vAnswer = await showDialog<({String host, String name})>(
      context: context,
      builder: (_) => _AddDialog(controller: widget.controller),
    );
    if (vAnswer != null) {
      await _add(vAnswer.host, pName: vAnswer.name);
    }
  }

  Future<void> _search() async {
    final vTexts = AppLocalizations.of(context);
    setState(() => _searching = true);
    final vKnown = widget.controller.units.map((pUnit) => pUnit.host).toSet();
    List<String> vFound;
    try {
      vFound = (await widget.controller.discover().toList())
          .where((pHost) => !vKnown.contains(pHost))
          .toList();
    } on Object {
      vFound = [];
    }
    if (!mounted) {
      return;
    }
    setState(() => _searching = false);
    if (vFound.isEmpty) {
      _say(vTexts.acFoundNone);
      return;
    }
    final vChosen = await showDialog<String>(
      context: context,
      builder: (pDialog) => SimpleDialog(
        title: Text(vTexts.acSearch),
        children: [
          for (final vHost in vFound)
            SimpleDialogOption(onPressed: () => Navigator.pop(pDialog, vHost), child: Text(vHost)),
        ],
      ),
    );
    if (vChosen != null) {
      await _add(vChosen);
    }
  }

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);

    return Scaffold(
      appBar: AppBar(
        title: Text(vTexts.acTitle),
        actions: [
          IconButton(
            tooltip: vTexts.acRefresh,
            icon: const Icon(Icons.refresh),
            onPressed: () => unawaited(widget.controller.refresh()),
          ),
          IconButton(
            tooltip: vTexts.acSearch,
            icon: const Icon(Icons.wifi_find),
            onPressed: _searching ? null : _search,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addChoice,
        icon: const Icon(Icons.add),
        label: Text(widget.onecta == null ? vTexts.acAdd : vTexts.acAddShort),
      ),
      body: ListenableBuilder(
        listenable: Listenable.merge([
          widget.controller,
          widget.sensors,
          if (widget.onecta != null) widget.onecta!,
        ]),
        builder: (pContext, _) {
          final vUnits = widget.controller.units;
          if (_searching) {
            return Center(child: Text(vTexts.acSearching));
          }
          if (vUnits.isEmpty && widget.onecta == null) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Text(vTexts.acEmpty, textAlign: TextAlign.center),
              ),
            );
          }

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
            children: [
              if (vUnits.isEmpty) Text(vTexts.acEmpty),
              for (final vUnit in vUnits) ...[
                AcCard(unit: vUnit, controller: widget.controller, sensors: widget.sensors),
                const SizedBox(height: 12),
              ],
              if (widget.onecta != null) ..._cloud(vTexts),
            ],
          );
        },
      ),
    );
  }
}

/// Saisie de l'adresse et du nom d'une climatisation. Les champs vivent dans cette boîte : ils ne
/// sont détruits qu'avec elle, après sa fermeture.
class _AddDialog extends StatefulWidget {
  const _AddDialog({required this.controller});

  final AcController controller;

  @override
  State<_AddDialog> createState() => _AddDialogState();
}

class _AddDialogState extends State<_AddDialog> {
  final _host = TextEditingController();
  final _name = TextEditingController();
  ModuleProbe? _probe;
  var _probing = false;

  Future<void> _test() async {
    setState(() {
      _probing = true;
      _probe = null;
    });
    final vResult = await widget.controller.probe(_host.text);
    if (mounted) {
      setState(() {
        _probing = false;
        _probe = vResult;
      });
    }
  }

  @override
  void dispose() {
    _host.dispose();
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);

    return AlertDialog(
      title: Text(vTexts.acAdd),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _host,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(labelText: vTexts.acAddressLabel),
          ),
          TextField(
            controller: _name,
            decoration: InputDecoration(labelText: vTexts.acNameLabel),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              key: const Key('probe-module'),
              onPressed: _probing ? null : _test,
              child: Text(vTexts.acProbe),
            ),
          ),
          if (_probe case final ModuleProbe vProbe) ...[
            Text(
              vProbe.identityOk
                  ? vTexts.acProbeIdentityOk(vProbe.name ?? '')
                  : vTexts.acProbeIdentityFail(vProbe.identityProblem!),
            ),
            Text(
              vProbe.stateOk
                  ? vTexts.acProbeStateOk
                  : vTexts.acProbeStateFail(vProbe.stateProblem!),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(pContext), child: Text(vTexts.cancel)),
        FilledButton(
          onPressed: () => Navigator.pop(pContext, (host: _host.text, name: _name.text)),
          child: Text(vTexts.save),
        ),
      ],
    );
  }
}

/// Carte d'une climatisation.
class AcCard extends StatelessWidget {
  const AcCard({super.key, required this.unit, required this.controller, required this.sensors});

  final AcUnit unit;
  final AcController controller;
  final SensorsController sensors;

  Future<void> _command(BuildContext pContext, Future<bool> Function() pSend) async {
    final vTexts = AppLocalizations.of(pContext);
    final vOk = await pSend();
    if (!vOk && pContext.mounted) {
      ScaffoldMessenger.of(pContext).showSnackBar(SnackBar(content: Text(vTexts.acCommandFailed)));
    }
  }

  Future<void> _confirmRemove(BuildContext pContext) async {
    final vTexts = AppLocalizations.of(pContext);
    final vOk = await showDialog<bool>(
      context: pContext,
      builder: (pDialog) => AlertDialog(
        content: Text(vTexts.acRemoveConfirm(unit.name)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(pDialog, false), child: Text(vTexts.cancel)),
          FilledButton(onPressed: () => Navigator.pop(pDialog, true), child: Text(vTexts.acRemove)),
        ],
      ),
    );
    if (vOk ?? false) {
      await controller.remove(unit.host);
    }
  }

  static String _modeLabel(AppLocalizations pTexts, DaikinMode pMode) => switch (pMode) {
    DaikinMode.auto => pTexts.acModeAuto,
    DaikinMode.cool => pTexts.acModeCool,
    DaikinMode.heat => pTexts.acModeHeat,
    DaikinMode.dry => pTexts.acModeDry,
    DaikinMode.fan => pTexts.acModeFan,
  };

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vTheme = Theme.of(pContext).textTheme;
    final vColors = HomeColors.of(pContext);
    final vNumber = NumberFormat('0.0', Localizations.localeOf(pContext).toString());
    final vUnits = UnitsScope.of(pContext);
    final vStatus = controller.statusOf(unit.host);
    final vState = vStatus?.state;
    final vControl = vState?.control;
    final vSensorList = sensors.sensors;
    final vLinked = sensors.sensors.where((pSensor) => pSensor.name == unit.sensorName).firstOrNull;
    final vReading = vLinked?.last;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text(unit.name, style: vTheme.titleMedium)),
                IconButton(
                  tooltip: vTexts.acRemove,
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => _confirmRemove(pContext),
                ),
              ],
            ),
            if (vStatus == null)
              const LinearProgressIndicator()
            else if (vControl == null)
              Text(vTexts.acUnreachable, style: TextStyle(color: vColors.warning))
            else ...[
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(vTexts.acPower),
                value: vControl.power,
                onChanged: (pOn) =>
                    _command(pContext, () => controller.setPower(unit.host, pOn: pOn)),
              ),
              Wrap(
                spacing: 8,
                children: [
                  for (final vMode in [DaikinMode.auto, DaikinMode.cool, DaikinMode.heat])
                    ChoiceChip(
                      label: Text(_modeLabel(vTexts, vMode)),
                      selected: vControl.mode == vMode,
                      onSelected: (_) =>
                          _command(pContext, () => controller.setMode(unit.host, vMode)),
                    ),
                  if (vControl.mode == DaikinMode.dry || vControl.mode == DaikinMode.fan)
                    ChoiceChip(
                      label: Text(_modeLabel(vTexts, vControl.mode!)),
                      selected: true,
                      onSelected: null,
                    ),
                ],
              ),
              const SizedBox(height: 8),
              if (vControl.setpointDegrees == null)
                Text(vTexts.acNoSetpoint)
              else
                Row(
                  children: [
                    IconButton(
                      tooltip: vTexts.acLower,
                      icon: const Icon(Icons.remove),
                      onPressed: () => _command(
                        pContext,
                        () => controller.setSetpoint(unit.host, vControl.setpointDegrees! - 0.5),
                      ),
                    ),
                    Text(
                      vTexts.acSetpoint(vUnits.temp(vControl.setpointDegrees!)),
                      style: vTheme.titleMedium?.copyWith(color: vColors.temperature),
                    ),
                    IconButton(
                      tooltip: vTexts.acRaise,
                      icon: const Icon(Icons.add),
                      onPressed: () => _command(
                        pContext,
                        () => controller.setSetpoint(unit.host, vControl.setpointDegrees! + 0.5),
                      ),
                    ),
                  ],
                ),
              if (vState!.sensors.indoorTemp != null)
                Text(vTexts.acIndoor(vUnits.temp(vState.sensors.indoorTemp!))),
              if (vState.sensors.outdoorTemp != null)
                Text(vTexts.acOutdoor(vUnits.temp(vState.sensors.outdoorTemp!))),
            ],
            const SizedBox(height: 8),
            Row(
              children: [
                Text(vTexts.acSensor),
                const SizedBox(width: 12),
                Expanded(
                  child: DropdownButton<String?>(
                    isExpanded: true,
                    value: vLinked?.name,
                    items: [
                      DropdownMenuItem<String?>(
                        value: null,
                        child: Text(vTexts.acSensorNone, overflow: TextOverflow.ellipsis),
                      ),
                      for (final vSensor in vSensorList)
                        DropdownMenuItem<String?>(
                          value: vSensor.name,
                          child: Text(vSensor.title, overflow: TextOverflow.ellipsis),
                        ),
                    ],
                    onChanged: (pName) => unawaited(controller.linkSensor(unit.host, pName)),
                  ),
                ),
              ],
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
