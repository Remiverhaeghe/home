import 'dart:typed_data';

import 'package:flutter/material.dart';

import 'package:intl/intl.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/heating_costs.dart';
import '../logic/monthly_costs.dart';
import '../logic/regulated_tariff.dart';
import '../logic/week_energy.dart';
import '../state/ac_controller.dart';
import '../state/house_controller.dart';
import '../state/pellet_controller.dart';
import '../state/plan_controller.dart';
import '../state/sensors_controller.dart';
import '../storage/jalon_meters_store.dart';
import '../storage/season_store.dart';
import 'action_label.dart';
import 'dashboard_title.dart';
import 'key_tiles.dart';
import 'theme.dart';
import 'heating_cost_bars.dart';
import 'heating_month_costs.dart';
import 'heat_ready_card.dart';
import 'heating_insights_section.dart';
import 'heating_more_section.dart';
import 'forecast_section.dart';
import 'help_button.dart';
import 'week_energy_wheel.dart';
import 'heating_plus_section.dart';
import 'hour_choice.dart';

/// Bilan du chauffage : heures de marche de chaque clim et du poêle, énergie et coût estimés avec
/// ce que l'utilisateur a donné (puissance, prix du kWh, prix du sac), et suivi du budget mensuel.
class HeatingReportScreen extends StatelessWidget {
  const HeatingReportScreen({
    super.key,
    required this.ac,
    this.pellet,
    this.sensors,
    this.house,
    this.plan,
    this.seasons,
    this.meters,
    this.saveFile,
    this.clock = DateTime.now,
  });

  final AcController ac;
  final PelletController? pellet;

  /// Capteurs et pièces : sans eux, la section des lectures croisées ne montre que la saison.
  final SensorsController? sensors;
  final HouseController? house;

  /// Planning des pièces : sans lui, la suite du bilan (heure de départ, week-end, confort) manque.
  final PlanController? plan;

  /// Saisons gardées et objectif de dépense ; sans lui, ces lignes n'apparaissent pas.
  final SeasonStore? seasons;

  /// Relevés du compteur d'électricité de Jalon ; sans lui, la consommation réelle manque.
  final JalonMetersStore? meters;

  /// Enregistre un fichier ; sans lui, pas d'export CSV.
  final Future<bool> Function(String pFileName, Uint8List pBytes)? saveFile;
  final DateTime Function() clock;

  /// Coût du poêle sur [pDays] jours, null sans poêle, sans débit ou sans prix du sac.
  double? _stoveCost(int pDays, DateTime pNow) {
    final vRuns = pellet?.runs;

    return vRuns?.costFor(vRuns.kgFor(vRuns.hoursOver(pDays, pNow)));
  }

  Future<void> _edit(BuildContext pContext) async {
    final vChoice = await showDialog<_HeatingChoice>(
      context: pContext,
      builder: (_) => _HeatingDialog(ac: ac),
    );
    if (vChoice != null) {
      await ac.setHeating(
        pKwByHost: vChoice.kwByHost,
        pPricePerKwh: vChoice.price,
        pMonthlyBudget: vChoice.budget,
        pOffPeak: vChoice.offPeak,
        pOffPeakPrice: vChoice.offPeakPrice,
        pProvider: vChoice.provider,
        pMonthlyFee: vChoice.monthlyFee,
      );
    }
  }

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vLocale = Localizations.localeOf(pContext).toString();
    final vHours = NumberFormat('0.0', vLocale);
    final vMoney = NumberFormat('0.00', vLocale);

    return Scaffold(
      appBar: AppBar(
        title: Text(vTexts.heatingReportTitle),
        actions: const [HelpButton(topic: HelpTopic.heating)],
      ),
      body: ListenableBuilder(
        listenable: Listenable.merge([ac, ?pellet, ?sensors, ?house]),
        builder: (pContext, _) {
          final vNow = clock();
          final vRuns = ac.runs;
          final vHosts = [for (final vUnit in ac.reportUnits) vUnit.host];
          final vClimMonth = vHosts.isEmpty ? 0.0 : vRuns.totalCost(vHosts, 30, vNow);
          final vStoveConfigured = pellet?.stove != null;
          final vStoveMonth = vStoveConfigured ? _stoveCost(30, vNow) : 0.0;
          final vTotal = vClimMonth == null || vStoveMonth == null
              ? null
              : vClimMonth + vStoveMonth;
          final vBudget = vRuns.monthlyBudget;

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (ac.reportUnits.isEmpty && !vStoveConfigured)
                Text(vTexts.heatingEmpty)
              else ...[
                for (final vUnit in ac.reportUnits) ...[
                  Builder(
                    builder: (pContext) {
                      final vLog = vRuns.logOf(vUnit.host);
                      final vWeek = vLog.hoursOver(7, vNow);
                      final vBefore = vLog.hoursPreviousWeek(vNow);
                      final vKwh = vRuns.kwhOver(vUnit.host, 7, vNow);
                      final vCost = vRuns.costOver(vUnit.host, 7, vNow);

                      return Card(
                        child: ListTile(
                          title: Text(vUnit.name),
                          subtitle: Text(
                            [
                              vTexts.heatingHours(vHours.format(vWeek), vHours.format(vBefore)),
                              if (vKwh != null) vTexts.heatingKwh(vHours.format(vKwh)),
                              if (vCost != null) vTexts.heatingCost(vMoney.format(vCost)),
                            ].join('\n'),
                          ),
                          isThreeLine: vKwh != null,
                        ),
                      );
                    },
                  ),
                ],
                if (vStoveConfigured)
                  Card(
                    child: ListTile(
                      title: Text(pellet!.stove!.name),
                      subtitle: Text(_stoveText(vTexts, vHours, vMoney, vNow)),
                    ),
                  ),
                WeekEnergyWheel(
                  energy: weekEnergyOf(
                    pRuns: vRuns,
                    pHosts: vHosts,
                    pPellet: pellet?.runs,
                    pNow: vNow,
                  ),
                ),
                const SizedBox(height: 12),
                ForecastSection(ac: ac, pellet: pellet, now: vNow),
                const SizedBox(height: 12),
                DashboardTitle(icon: Icons.calendar_month, text: vTexts.heatingMonthTitle),
                const SizedBox(height: 4),
                if (vTotal == null)
                  Text(vTexts.heatingMissing)
                else ...[
                  _MonthTiles(
                    total: vTotal,
                    budget: vBudget,
                    stoveShare: stoveShare(vStoveMonth, vClimMonth),
                    money: vMoney,
                  ),
                  const SizedBox(height: 8),
                  HeatingCostBars(
                    costs: [
                      for (final vUnit in ac.reportUnits)
                        (name: vUnit.name, cost: vRuns.costOver(vUnit.host, 30, vNow) ?? 0),
                      if (vStoveConfigured)
                        (name: pellet!.stove!.name, cost: _stoveCost(30, vNow) ?? 0),
                    ],
                  ),
                  HeatingMonthCosts(
                    months: monthlyCosts(vRuns, vHosts, vNow),
                    names: {for (final vUnit in ac.reportUnits) vUnit.host: vUnit.name},
                  ),
                ],
              ],
              if (ac.reportUnits.isNotEmpty || vStoveConfigured)
                HeatingInsightsSection(
                  ac: ac,
                  pellet: pellet,
                  sensors: sensors,
                  house: house,
                  now: vNow,
                ),
              if (ac.reportUnits.isNotEmpty || vStoveConfigured)
                HeatingMoreSection(
                  ac: ac,
                  pellet: pellet,
                  sensors: sensors,
                  house: house,
                  now: vNow,
                  store: seasons,
                  saveFile: saveFile,
                ),
              if (plan != null && sensors != null && ac.units.isNotEmpty)
                HeatingPlusSection(
                  ac: ac,
                  plan: plan!,
                  sensors: sensors!,
                  now: vNow,
                  meters: meters,
                ),
              if (plan != null && sensors != null && ac.units.isNotEmpty)
                HeatReadyCard(ac: ac, plan: plan!, sensors: sensors!, now: vNow),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => _edit(pContext),
                  child: ActionLabel(Icons.check, vTexts.heatingSet),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  String _stoveText(
    AppLocalizations pTexts,
    NumberFormat pHours,
    NumberFormat pMoney,
    DateTime pNow,
  ) {
    final vRuns = pellet!.runs;
    final vWeek = vRuns.hoursOver(7, pNow);
    final vCost = _stoveCost(7, pNow);

    return [
      pTexts.heatingHours(pHours.format(vWeek), pHours.format(vRuns.hoursPreviousWeek(pNow))),
      if (vCost != null) pTexts.heatingCost(pMoney.format(vCost)),
    ].join('\n');
  }
}

/// Ce que l'utilisateur a saisi dans la boîte des réglages de coût.
typedef _HeatingChoice = ({
  Map<String, double> kwByHost,
  double? price,
  double? budget,
  OffPeak? offPeak,
  double? offPeakPrice,
  String? provider,
  double? monthlyFee,
});

/// Saisie de la puissance de chaque clim, du prix du kWh et du budget mensuel. Les champs vivent
/// dans cette boîte.
class _HeatingDialog extends StatefulWidget {
  const _HeatingDialog({required this.ac});

  final AcController ac;

  @override
  State<_HeatingDialog> createState() => _HeatingDialogState();
}

class _HeatingDialogState extends State<_HeatingDialog> {
  late final _price = TextEditingController(text: _text(widget.ac.runs.pricePerKwh));
  late final _budget = TextEditingController(text: _text(widget.ac.runs.monthlyBudget));
  late final _offPrice = TextEditingController(text: _text(widget.ac.runs.offPeakPrice));
  late final _provider = TextEditingController(text: widget.ac.runs.provider ?? '');
  late final _fee = TextEditingController(text: _text(widget.ac.runs.monthlyFee));
  late int? _offFrom = widget.ac.runs.offPeak?.startHour;
  late int? _offTo = widget.ac.runs.offPeak?.endHour;
  bool _hoursFilled = false;
  late final _kw = {
    for (final vUnit in widget.ac.reportUnits)
      vUnit.host: TextEditingController(text: _text(widget.ac.runs.kwByHost[vUnit.host])),
  };

  static String _text(double? pValue) => pValue == null ? '' : '$pValue'.replaceAll('.', ',');

  /// Remplit les champs avec un tarif réglementé ; l'utilisateur les corrige ensuite à sa guise.
  void _fill(RegulatedTariff pTariff) {
    _provider.text = pTariff.name;
    _fee.text = _text(pTariff.monthlyFee);
    _price.text = _text(pTariff.pricePerKwh);
    _offPrice.text = _text(pTariff.offPeakPrice);
    // Les heures creuses suivent le forfait : celles de l'option, ou aucune pour la Base
    setState(() {
      _offFrom = pTariff.offPeakFrom;
      _offTo = pTariff.offPeakTo;
      _hoursFilled = pTariff.offPeakFrom != null;
    });
  }

  static double? _parse(String pText) {
    final vValue = double.tryParse(pText.trim().replaceAll(',', '.'));

    return vValue != null && vValue > 0 ? vValue : null;
  }

  @override
  void dispose() {
    _price.dispose();
    _budget.dispose();
    _offPrice.dispose();
    _provider.dispose();
    _fee.dispose();
    for (final vController in _kw.values) {
      vController.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    const vKeyboard = TextInputType.numberWithOptions(decimal: true);

    return AlertDialog(
      title: Text(vTexts.heatingSet),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: Text(vTexts.heatingHomeTariff, style: Theme.of(pContext).textTheme.titleSmall),
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: Wrap(
                spacing: 8,
                children: [
                  for (final (vIndex, vTariff) in regulatedTariffs.indexed)
                    ActionChip(
                      key: Key('tariff-preset-$vIndex'),
                      label: Text(vTexts.heatingPreset(vTariff.name)),
                      onPressed: () => _fill(vTariff),
                    ),
                ],
              ),
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                vTexts.heatingPresetHint(regulatedTariffDate),
                style: Theme.of(pContext).textTheme.bodySmall,
              ),
            ),
            TextField(
              key: const Key('tariff-provider'),
              controller: _provider,
              decoration: InputDecoration(labelText: vTexts.heatingProvider),
            ),
            TextField(
              key: const Key('tariff-fee'),
              controller: _fee,
              keyboardType: vKeyboard,
              decoration: InputDecoration(
                labelText: vTexts.heatingFee,
                helperText: vTexts.heatingFeeHelp,
                helperMaxLines: 3,
              ),
            ),
            TextField(
              controller: _price,
              keyboardType: vKeyboard,
              decoration: InputDecoration(labelText: vTexts.heatingPrice),
            ),
            TextField(
              key: const Key('off-peak-price'),
              controller: _offPrice,
              keyboardType: vKeyboard,
              decoration: InputDecoration(
                labelText: vTexts.heatingOffPrice,
                helperText: vTexts.heatingOffHelp,
                helperMaxLines: 3,
              ),
            ),
            HourChoice(
              key: const Key('off-peak-from'),
              label: vTexts.heatingOffFrom,
              value: _offFrom,
              onChanged: (pHour) => setState(() => _offFrom = pHour),
            ),
            HourChoice(
              key: const Key('off-peak-to'),
              label: vTexts.heatingOffTo,
              value: _offTo,
              onChanged: (pHour) => setState(() => _offTo = pHour),
            ),
            if (_hoursFilled)
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  vTexts.heatingOffHoursHint(_offFrom!, _offTo!),
                  key: const Key('off-peak-hint'),
                  style: Theme.of(pContext).textTheme.bodySmall,
                ),
              ),
            TextField(
              controller: _budget,
              keyboardType: vKeyboard,
              decoration: InputDecoration(labelText: vTexts.heatingBudget),
            ),
            for (final vUnit in widget.ac.reportUnits)
              TextField(
                controller: _kw[vUnit.host],
                keyboardType: vKeyboard,
                decoration: InputDecoration(
                  labelText: vTexts.heatingKw(vUnit.name),
                  helperText: vTexts.heatingKwHelp,
                  helperMaxLines: 3,
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(pContext),
          child: ActionLabel(Icons.close, vTexts.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.pop<_HeatingChoice>(pContext, (
            kwByHost: {
              for (final vEntry in _kw.entries)
                if (_parse(vEntry.value.text) != null) vEntry.key: _parse(vEntry.value.text)!,
            },
            price: _parse(_price.text),
            budget: _parse(_budget.text),
            offPeak: _offFrom != null && _offTo != null
                ? OffPeak(startHour: _offFrom!, endHour: _offTo!)
                : null,
            offPeakPrice: _parse(_offPrice.text),
            provider: _provider.text.trim().isEmpty ? null : _provider.text.trim(),
            monthlyFee: _parse(_fee.text),
          )),
          child: ActionLabel(Icons.check, vTexts.save),
        ),
      ],
    );
  }
}

/// Le mois de chauffage en tuiles : dépense sur 30 jours et budget, part du poêle et des clims,
/// économie d'un degré de moins (et de nuit seulement).
class _MonthTiles extends StatelessWidget {
  const _MonthTiles({
    required this.total,
    required this.budget,
    required this.stoveShare,
    required this.money,
  });

  final double total;
  final double? budget;
  final double? stoveShare;
  final NumberFormat money;

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vColors = HomeColors.of(pContext);
    final vBudget = budget;
    final vState = vBudget == null ? null : budgetState(total, vBudget);
    final vShare = stoveShare;

    return KeyTileGrid(
      tiles: [
        KeyTile(
          icon: Icons.euro,
          label: vTexts.tileCost30,
          value: vTexts.tileEuros(money.format(total)),
          detail: vBudget == null
              ? null
              : switch (vState!) {
                  BudgetState.ok => vTexts.tileBudgetOk(money.format(vBudget)),
                  BudgetState.near => vTexts.tileBudgetNear(money.format(vBudget)),
                  BudgetState.over => vTexts.tileBudgetOver(money.format(vBudget)),
                },
          color: switch (vState) {
            BudgetState.over => vColors.warning,
            BudgetState.near => vColors.temperature,
            _ => vColors.good,
          },
          valueKey: const Key('heating-total'),
        ),
        if (vShare != null)
          KeyTile(
            icon: Icons.pie_chart_outline,
            label: vTexts.tileStoveClims,
            value: '${(vShare * 100).round()} / ${100 - (vShare * 100).round()} %',
            color: vColors.temperature,
            valueKey: const Key('heating-share'),
          ),
        KeyTile(
          icon: Icons.thermostat_auto,
          label: vTexts.tileOneDegreeLess,
          value: vTexts.tileMinusEuros(money.format(degreeSaving(total))),
          detail: vTexts.tileNightOnly(money.format(nightDegreeSaving(total))),
          color: vColors.good,
          valueKey: const Key('heating-degree'),
        ),
      ],
    );
  }
}
