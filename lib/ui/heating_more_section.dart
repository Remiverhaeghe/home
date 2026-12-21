import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/energy_insights.dart';
import '../logic/heating_more.dart';
import '../logic/pdf_report.dart';
import '../logic/reading.dart';
import '../state/ac_controller.dart';
import '../state/house_controller.dart';
import '../state/pellet_controller.dart';
import '../state/sensors_controller.dart';
import '../storage/season_store.dart';
import 'action_label.dart';
import 'analysis_blocks.dart';
import 'dashboard_title.dart';
import 'key_tiles.dart';
import 'theme.dart';
import 'heating_goal_dialog.dart';
import 'units_scope.dart';
import 'expandable_text.dart';

/// Suite du bilan chauffage : coût d'un degré, deux saisons côte à côte, montée en température qui
/// ralentit, nuits, ouvertures de fenêtre, chaleur du poêle, seuil de rendement, objectif de saison
/// et export CSV. Une ligne n'apparaît que si Home a de quoi la calculer.
class HeatingMoreSection extends StatefulWidget {
  const HeatingMoreSection({
    super.key,
    required this.ac,
    required this.now,
    this.pellet,
    this.sensors,
    this.house,
    this.store,
    this.saveFile,
  });

  final AcController ac;
  final PelletController? pellet;
  final SensorsController? sensors;
  final HouseController? house;
  final DateTime now;

  /// Saisons gardées et objectif ; sans lui, ces deux lignes n'apparaissent pas.
  final SeasonStore? store;

  /// Enregistre un fichier ; sans lui, pas d'export.
  final Future<bool> Function(String pFileName, Uint8List pBytes)? saveFile;

  @override
  State<HeatingMoreSection> createState() => _HeatingMoreSectionState();
}

class _HeatingMoreSectionState extends State<HeatingMoreSection> {
  var _data = const SeasonData();

  @override
  void initState() {
    super.initState();
    _load();
  }

  SeasonReport _report() => seasonReport(
    pUnits: widget.ac.reportUnits,
    pRuns: widget.ac.runs,
    pPellet: widget.pellet?.stove == null ? null : widget.pellet!.runs,
    pNow: widget.now,
  );

  Future<void> _load() async {
    final vStore = widget.store;
    if (vStore == null) {
      return;
    }
    final vData = await vStore.load();
    final vSeasons = updatedSeasons(vData.seasons, _report(), widget.now);
    final vUpdated = identical(vSeasons, vData.seasons) ? vData : vData.withSeasons(vSeasons);
    if (!identical(vUpdated, vData)) {
      await vStore.save(vUpdated);
    }
    if (mounted) {
      setState(() => _data = vUpdated);
    }
  }

  Future<void> _setGoal() async {
    final vGoal = await askHeatingGoal(context, _data.goal);
    final vStore = widget.store;
    if (vGoal == null || vStore == null) {
      return;
    }
    final vUpdated = _data.withGoal(vGoal);
    await vStore.save(vUpdated);
    if (mounted) {
      setState(() => _data = vUpdated);
    }
  }

  Future<void> _export() async {
    final vTexts = AppLocalizations.of(context);
    final vMessenger = ScaffoldMessenger.of(context);
    final vSave = widget.saveFile;
    if (vSave == null) {
      return;
    }
    final vCsv = heatingCsv({
      for (final vUnit in widget.ac.reportUnits)
        vUnit.name: widget.ac.runs.logOf(vUnit.host).minutesByDay,
      if (widget.pellet?.stove != null)
        widget.pellet!.stove!.name: widget.pellet!.runs.minutesByDay,
    });
    final vSaved = await vSave('chauffage.csv', Uint8List.fromList(utf8.encode(vCsv)));
    vMessenger.showSnackBar(
      SnackBar(content: Text(vSaved ? vTexts.moreExportDone : vTexts.moreExportFailed)),
    );
  }

  Future<void> _exportSeasons() async {
    final vTexts = AppLocalizations.of(context);
    final vMessenger = ScaffoldMessenger.of(context);
    final vSaved = await widget.saveFile!(
      'home-saisons.pdf',
      buildSeasonReportPdf(_data, widget.now, pUnits: UnitsScope.of(context)),
    );
    vMessenger.showSnackBar(
      SnackBar(content: Text(vSaved ? vTexts.moreExportDone : vTexts.moreExportFailed)),
    );
  }

  /// Capteurs de l'intérieur : un capteur placé dehors ne dit rien du chauffage.
  List<Sensor> _indoor() => [
    for (final vSensor in widget.sensors?.sensors ?? const <Sensor>[])
      if (!(widget.house?.house.placeOf(vSensor.name).outdoor ?? false)) vSensor,
  ];

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vUnits = UnitsScope.of(pContext);
    final vLocale = Localizations.localeOf(pContext).toString();
    final vMoney = NumberFormat('0.00', vLocale);
    final vNumber = NumberFormat('0.0', vLocale);
    final vTheme = Theme.of(pContext).textTheme;
    final vNow = widget.now;

    final vRooms = widget.house == null
        ? const <String, double>{}
        : costByRoom(
            pUnits: widget.ac.units,
            pRuns: widget.ac.runs,
            pHouse: widget.house!.house,
            pDays: 30,
            pNow: vNow,
          );
    final vPair = seasonPair(_data.seasons, vNow);
    final vStoveKwh = widget.pellet?.stove == null
        ? null
        : stoveHeatKwh(widget.pellet!.runs, 30, vNow);
    final vCop = widget.pellet == null
        ? null
        : breakEvenCop(fuelPrices(widget.pellet!.runs, widget.ac.runs));
    final vGoal = _data.goal;
    final vReport = _report();
    final vSpent = vReport.cost;
    final vProgress = vGoal == null || vSpent == null
        ? null
        : goalProgress(
            pSpent: vSpent,
            pGoal: vGoal,
            pDaysDone: vNow.difference(seasonStart(vNow)).inDays + 1,
            pSeasonDays: seasonLengthDays(vNow),
          );
    final vSlow = <(String, int)>[];
    final vNights = <(String, double)>[];
    final vWindows = <(String, int)>[];
    for (final vSensor in _indoor()) {
      final vRatio = heatingSlowdown(vSensor.readings, vNow);
      if (vRatio != null && isSlowdownAlert(vRatio)) {
        vSlow.add((vSensor.title, ((vRatio - 1) * 100).round()));
      }
      final vNight = nightMean(vSensor.readings, vNow);
      if (vNight != null) {
        vNights.add((vSensor.title, vNight));
      }
      final vCount = windowEpisodes(vSensor.readings, vNow);
      if (vCount > 0) {
        vWindows.add((vSensor.title, vCount));
      }
    }

    final vColors = HomeColors.of(pContext);
    String seasonName(int pYear) => '$pYear-${pYear + 1}';
    KeyTile seasonTile(SeasonRecord pRecord, int pYear, String pKey) => KeyTile(
      icon: Icons.date_range,
      label: seasonName(pYear),
      value: pRecord.cost == null
          ? vTexts.tileHoursValue(vNumber.format(pRecord.climHours + pRecord.stoveHours))
          : vTexts.tileEuros(vMoney.format(pRecord.cost!)),
      detail: vTexts.tileSeasonRecord(
        vNumber.format(pRecord.climHours + pRecord.stoveHours),
        pRecord.days,
      ),
      color: vColors.temperature,
      valueKey: Key(pKey),
    );
    final vTiles = [
      for (final vRoom in vRooms.entries)
        if (vRoom.key.isNotEmpty)
          KeyTile(
            icon: Icons.add_circle_outline,
            label: vRoom.key,
            value: vTexts.tilePlusEuros(vMoney.format(setpointStepCost(vRoom.value))),
            detail: vTexts.tileOneDegreeMore,
            color: vColors.temperature,
            valueKey: Key('more-setpoint-${vRoom.key}'),
          ),
      if (vPair.previous != null && vPair.current != null) ...[
        seasonTile(vPair.current!, seasonStart(vNow).year, 'more-season-now'),
        seasonTile(vPair.previous!, seasonStart(vNow).year - 1, 'more-season-before'),
      ],
      for (final vItem in vNights)
        KeyTile(
          icon: Icons.nightlight_outlined,
          label: vItem.$1,
          value: vUnits.temp(vItem.$2),
          detail: vTexts.tileNightMean,
          color: vColors.humidity,
          valueKey: Key('more-night-${vItem.$1}'),
        ),
      if (vStoveKwh != null)
        KeyTile(
          icon: Icons.local_fire_department_outlined,
          label: vTexts.tileStoveHeat,
          value: vTexts.tileKwh(vNumber.format(vStoveKwh)),
          detail: vTexts.tileOver30Days,
          color: vColors.temperature,
          valueKey: const Key('more-stove-heat'),
        ),
      if (vCop != null)
        KeyTile(
          icon: Icons.balance,
          label: vTexts.tileBreakEven,
          value: vTexts.tileCop(vNumber.format(vCop)),
          detail: vTexts.tileBreakEvenDetail,
          color: vColors.good,
          valueKey: const Key('more-break-even'),
        ),
    ];

    final vRows = <Widget>[
      if (vTiles.isNotEmpty) KeyTileGrid(tiles: vTiles),
      if (vPair.previous != null && vPair.current != null)
        ExpandableText(vTexts.moreSeasonsHint, style: vTheme.bodySmall),
      for (final vItem in vSlow)
        InfoLine(
          icon: Icons.speed,
          color: vColors.warning,
          textKey: Key('more-slow-${vItem.$1}'),
          text: vTexts.moreSlowLine(vItem.$1, vItem.$2),
        ),
      for (final vItem in vWindows)
        InfoLine(
          icon: Icons.window,
          color: vColors.humidity,
          textKey: Key('more-window-${vItem.$1}'),
          text: vTexts.moreWindowLine(vItem.$1, vItem.$2),
        ),
      if (widget.store != null) ...[
        if (vGoal != null) ...[
          const SizedBox(height: 8),
          Text(
            vProgress == null
                ? vTexts.moreGoalUnknown(vMoney.format(vGoal))
                : _goalText(vTexts, vMoney, vProgress),
            key: const Key('more-goal'),
          ),
          if (vSpent != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: LinearProgressIndicator(
                key: const Key('more-goal-bar'),
                value: (vSpent / vGoal).clamp(0, 1).toDouble(),
                color: (vProgress?.exceeded ?? false) || (vProgress?.projectedOver ?? false)
                    ? vColors.warning
                    : vColors.good,
                minHeight: 6,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
        ],
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            key: const Key('more-goal-set'),
            onPressed: _setGoal,
            child: ActionLabel(Icons.check, vTexts.moreGoalSet),
          ),
        ),
      ],
      if (widget.saveFile != null && _data.seasons.isNotEmpty)
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            key: const Key('more-season-pdf'),
            onPressed: _exportSeasons,
            icon: const Icon(Icons.picture_as_pdf_outlined),
            label: Text(vTexts.moreSeasonPdf),
          ),
        ),
      if (widget.saveFile != null &&
          (widget.ac.reportUnits.isNotEmpty || widget.pellet?.stove != null))
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            key: const Key('more-export'),
            onPressed: _export,
            icon: const Icon(Icons.ios_share),
            label: Text(vTexts.moreExport),
          ),
        ),
    ];
    if (vRows.isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 16),
        DashboardTitle(icon: Icons.insights, text: vTexts.moreTitle),
        const SizedBox(height: 4),
        ...vRows,
      ],
    );
  }

  String _goalText(AppLocalizations pTexts, NumberFormat pMoney, GoalProgress pProgress) {
    if (pProgress.exceeded) {
      return pTexts.moreGoalExceeded(pMoney.format(pProgress.goal), pMoney.format(pProgress.spent));
    }
    final vProjected = pProgress.projected;
    if (vProjected == null) {
      return pTexts.moreGoalUnknown(pMoney.format(pProgress.goal));
    }

    return pProgress.projectedOver
        ? pTexts.moreGoalOver(pMoney.format(pProgress.goal), pMoney.format(vProjected))
        : pTexts.moreGoalOk(pMoney.format(pProgress.goal), pMoney.format(vProjected));
  }
}
