import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/fire_and_log.dart';
import '../logic/ac_rooms.dart';
import '../logic/ac_units.dart';
import '../logic/daikin.dart';
import '../logic/onecta.dart';
import '../logic/onecta_account.dart';
import '../logic/onecta_plan.dart';
import '../state/ac_controller.dart';
import '../state/house_controller.dart';
import '../state/onecta_controller.dart';
import '../state/plan_controller.dart';
import '../state/sensors_controller.dart';
import 'action_label.dart';
import 'clim_boost_button.dart';
import 'clim_card.dart';
import 'onecta_fan_section.dart';
import 'debounced_setpoint.dart';
import 'onecta_account_section.dart';
import 'expandable_text.dart';

/// Climatisations Daikin de la maison : état, commandes, et lien avec le capteur de la pièce.
class AcScreen extends StatefulWidget {
  const AcScreen({
    super.key,
    required this.controller,
    required this.sensors,
    this.onecta,
    this.house,
    this.plan,
    this.openBrowser,
  });

  final AcController controller;
  final SensorsController sensors;

  /// Compte Daikin Onecta : ses clims s'affichent à la suite de celles du réseau de la maison, et
  /// « Ajouter » propose de le connecter.
  final OnectaController? onecta;

  /// Pièces des capteurs : les clims liées à des capteurs d'une même pièce se suivent sous son nom.
  final HouseController? house;

  /// Plan thermique : chaque clim peut y entrer ou en sortir d'ici, sans passer par l'écran du plan.
  final PlanController? plan;

  /// Ouvre une adresse dans le navigateur pour la connexion au compte ; remplacé dans les tests.
  final Future<bool> Function(Uri pUri)? openBrowser;

  @override
  State<AcScreen> createState() => _AcScreenState();
}

class _AcScreenState extends State<AcScreen> {
  bool _searching = false;

  @override
  void initState() {
    super.initState();
    fireAndLog('clims', widget.controller.refresh());
    fireAndLog('clims Onecta', widget.onecta?.refreshClims() ?? Future<void>.value());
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

  /// Pièce de la clim d'après le capteur auquel elle est liée.
  String? _roomOfSensor(String? pSensor) {
    final vRoom = pSensor == null ? null : widget.house?.house.places[pSensor]?.room;

    return vRoom == null || vRoom.isEmpty ? null : vRoom;
  }

  /// Titre d'une pièce au-dessus de ses clims.
  Widget _roomTitle(String pRoom) => Padding(
    padding: const EdgeInsets.only(bottom: 8, top: 4),
    child: Text(pRoom, style: Theme.of(context).textTheme.titleSmall),
  );

  Future<void> _openOnecta() =>
      showOnectaAccount(context, widget.onecta!, pOpenBrowser: widget.openBrowser);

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

  /// Clims du compte Onecta, à la suite de celles du réseau de la maison, avec les mêmes cartes.
  List<Widget> _cloud(AppLocalizations pTexts) {
    final vOnecta = widget.onecta!;

    return [
      const SizedBox(height: 8),
      Text(pTexts.acCloudTitle, style: Theme.of(context).textTheme.titleMedium),
      const SizedBox(height: 4),
      if (!vOnecta.connected) ...[
        ExpandableText(pTexts.acCloudHint),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            key: const Key('ac-cloud-manage'),
            onPressed: _openOnecta,
            icon: const Icon(Icons.cloud_outlined),
            label: Text(pTexts.onectaOpen),
          ),
        ),
      ] else if (vOnecta.clims.isEmpty)
        Text(pTexts.onectaNoClims),
      if (vOnecta.connected) ...[
        Text(pTexts.onectaUsed(vOnecta.usedToday, OnectaBudget.limit)),
        if (vOnecta.lastPoll != null)
          Text(
            pTexts.onectaLastPoll(
              MaterialLocalizations.of(context).formatTimeOfDay(
                TimeOfDay.fromDateTime(vOnecta.lastPoll!.toLocal()),
                alwaysUse24HourFormat: true,
              ),
            ),
            key: const Key('ac-cloud-last-poll'),
          ),
        const SizedBox(height: 8),
      ],
      for (final vGroup in groupByRoom(
        vOnecta.clims,
        (pClim) => _roomOfSensor(vOnecta.sensorLinks[pClim.key]),
      )) ...[
        if (vGroup.room != null) _roomTitle(vGroup.room!),
        for (final vClim in vGroup.items) ...[
          OnectaClimCard(
            clim: vClim,
            controller: vOnecta,
            sensors: widget.sensors,
            plan: widget.plan,
          ),
          const SizedBox(height: 12),
        ],
      ],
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
          if (widget.onecta != null)
            IconButton(
              key: const Key('ac-account'),
              tooltip: vTexts.onectaOpen,
              icon: const Icon(Icons.cloud_outlined),
              onPressed: _openOnecta,
            ),
          IconButton(
            tooltip: vTexts.acRefresh,
            icon: const Icon(Icons.refresh),
            onPressed: () => fireAndLog('clims', widget.controller.refresh()),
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
          if (widget.plan != null) widget.plan!,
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
              for (final vGroup in groupByRoom(
                vUnits,
                (pUnit) => _roomOfSensor(pUnit.sensorName),
              )) ...[
                if (vGroup.room != null) _roomTitle(vGroup.room!),
                for (final vUnit in vGroup.items) ...[
                  AcCard(
                    unit: vUnit,
                    controller: widget.controller,
                    sensors: widget.sensors,
                    quickSetpoint: widget.onecta?.quickSetpoint ?? onectaQuickSetpoint,
                    plan: widget.plan,
                  ),
                  const SizedBox(height: 12),
                ],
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
              child: ActionLabel(Icons.search, vTexts.acProbe),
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
        TextButton(
          onPressed: () => Navigator.pop(pContext),
          child: ActionLabel(Icons.close, vTexts.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(pContext, (host: _host.text, name: _name.text)),
          child: ActionLabel(Icons.check, vTexts.save),
        ),
      ],
    );
  }
}

ClimMode? _climMode(DaikinMode? pMode) => switch (pMode) {
  DaikinMode.auto => ClimMode.auto,
  DaikinMode.cool => ClimMode.cool,
  DaikinMode.heat => ClimMode.heat,
  DaikinMode.dry => ClimMode.dry,
  DaikinMode.fan => ClimMode.fan,
  null => null,
};

DaikinMode _daikinMode(ClimMode pMode) => switch (pMode) {
  ClimMode.auto => DaikinMode.auto,
  ClimMode.cool => DaikinMode.cool,
  ClimMode.heat => DaikinMode.heat,
  ClimMode.dry => DaikinMode.dry,
  ClimMode.fan => DaikinMode.fan,
};

/// Une climatisation du réseau de la maison, dans la carte commune.
class AcCard extends StatelessWidget {
  const AcCard({
    super.key,
    required this.unit,
    required this.controller,
    required this.sensors,
    required this.quickSetpoint,
    this.plan,
  });

  final PlanController? plan;
  final AcUnit unit;
  final AcController controller;
  final SensorsController sensors;
  final double quickSetpoint;

  /// Marche, puis le mode (froid et auto gardés, sinon chaud), puis la consigne du bouton.
  Future<bool> _quickOn(DaikinMode? pMode) async {
    if (!await controller.setPower(unit.host, pOn: true)) {
      return false;
    }
    final vMode = pMode == DaikinMode.cool || pMode == DaikinMode.auto ? pMode! : DaikinMode.heat;
    if (pMode != vMode && !await controller.setMode(unit.host, vMode)) {
      return false;
    }

    return controller.setSetpoint(unit.host, quickSetpoint);
  }

  @override
  Widget build(BuildContext pContext) {
    final vStatus = controller.statusOf(unit.host);
    final vState = vStatus?.state;
    final vControl = vState?.control;

    return ClimCard(
      id: unit.host,
      name: unit.name,
      sensors: sensors.sensors,
      quickSetpoint: quickSetpoint,
      loading: vStatus == null,
      problem: vStatus != null && vControl == null
          ? AppLocalizations.of(pContext).acUnreachable
          : null,
      power: vControl?.power ?? false,
      mode: _climMode(vControl?.mode),
      setpoint: vControl?.setpointDegrees,
      indoor: vState?.sensors.indoorTemp,
      outdoor: vState?.sensors.outdoorTemp,
      linkedSensor: unit.sensorName,
      onPower: (pOn) => controller.setPower(unit.host, pOn: pOn),
      onMode: (pMode) => controller.setMode(unit.host, _daikinMode(pMode)),
      onSetpoint: (pValue) => controller.setSetpoint(unit.host, pValue),
      onQuickOn: () => _quickOn(vControl?.mode),
      onLink: (pName) => fireAndLog('capteur de la clim', controller.linkSensor(unit.host, pName)),
      onRemove: () => controller.remove(unit.host),
      extra: plan == null
          ? null
          : ClimBoostButton(
              plan: plan!,
              host: unit.host,
              name: unit.name,
              apply: () async {
                await controller.refresh();
                await plan!.tick(DateTime.now());
              },
            ),
      inPlan: plan == null ? null : plan!.roomOf(unit.host) != null,
      onPlan: plan == null ? null : (pIn) => plan!.setInPlan(unit.host, pInPlan: pIn),
      planNeedsSensor: true,
    );
  }
}

ClimMode? _climModeOf(OnectaMode? pMode) => switch (pMode) {
  OnectaMode.auto => ClimMode.auto,
  OnectaMode.cooling => ClimMode.cool,
  OnectaMode.heating => ClimMode.heat,
  OnectaMode.dry => ClimMode.dry,
  OnectaMode.fanOnly => ClimMode.fan,
  null => null,
};

OnectaMode _onectaModeOf(ClimMode pMode) => switch (pMode) {
  ClimMode.auto => OnectaMode.auto,
  ClimMode.cool => OnectaMode.cooling,
  ClimMode.heat => OnectaMode.heating,
  ClimMode.dry => OnectaMode.dry,
  ClimMode.fan => OnectaMode.fanOnly,
};

/// Une climatisation du compte Onecta, dans la même carte que celles du réseau de la maison.
class OnectaClimCard extends StatelessWidget {
  const OnectaClimCard({
    super.key,
    required this.clim,
    required this.controller,
    required this.sensors,
    this.plan,
  });

  final PlanController? plan;
  final OnectaClim clim;
  final OnectaController controller;
  final SensorsController sensors;

  @override
  Widget build(BuildContext pContext) => ClimCard(
    id: clim.key,
    name: clim.name,
    sensors: sensors.sensors,
    quickSetpoint: controller.quickSetpoint,
    problem: clim.online ? null : AppLocalizations.of(pContext).onectaOffline,
    power: clim.on,
    mode: _climModeOf(clim.mode),
    setpoint: clim.setpoint,
    minSetpoint: clim.minSetpoint,
    maxSetpoint: clim.maxSetpoint,
    step: clim.step,
    indoor: clim.roomTemp,
    outdoor: clim.outdoorTemp,
    linkedSensor: controller.sensorLinks[clim.key],
    delay: onectaSetpointDelay,
    extra: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        OnectaFanControls(clim: clim, controller: controller),
        // Appliqué au prochain passage du plan (cinq minutes au plus), qui garde le budget d'appels
        if (plan != null) ClimBoostButton(plan: plan!, host: onectaHostOf(clim), name: clim.name),
      ],
    ),
    onPower: (pOn) => controller.setPower(clim, pOn: pOn),
    onMode: (pMode) => controller.setMode(clim, _onectaModeOf(pMode)),
    onSetpoint: (pValue) => controller.setSetpoint(clim, pValue),
    onQuickOn: () async =>
        await controller.apply(
          clim,
          pOn: true,
          pMode: switch (clim.mode) {
            OnectaMode.cooling => OnectaMode.cooling,
            OnectaMode.auto => OnectaMode.auto,
            _ => OnectaMode.heating,
          },
          pSetpoint: controller.quickSetpoint,
        ) !=
        null,
    onLink: (pName) => fireAndLog('capteur de la clim', controller.linkSensor(clim, pName)),
    inPlan: plan == null ? null : plan!.roomOf(onectaHostOf(clim)) != null,
    onPlan: plan == null ? null : (pIn) => plan!.setInPlan(onectaHostOf(clim), pInPlan: pIn),
  );
}
