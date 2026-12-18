import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/bill_check.dart';
import '../logic/comfort_score.dart';
import '../logic/heating_start.dart';
import '../logic/house_calendar.dart';
import '../logic/insights.dart';
import '../logic/jalon_meters.dart';
import '../logic/month_end.dart';
import '../logic/weekend_mode.dart';
import '../state/ac_controller.dart';
import '../state/plan_controller.dart';
import '../state/sensors_controller.dart';
import '../storage/jalon_meters_store.dart';
import 'action_label.dart';
import 'dashboard_title.dart';
import 'file_pickers.dart';
import 'units_scope.dart';

/// Suite du bilan chauffage : heure de départ, facture réelle, week-end, fin de mois, lectures en
/// retard et score de confort. Chaque ligne n'apparaît que si Home a de quoi la calculer.
class HeatingPlusSection extends StatefulWidget {
  const HeatingPlusSection({
    super.key,
    required this.ac,
    required this.plan,
    required this.sensors,
    required this.now,
    this.meters,
    this.pickFile = pickTextFile,
  });

  final AcController ac;
  final PlanController plan;
  final SensorsController sensors;
  final DateTime now;

  /// Relevés du compteur d'électricité repris de Jalon ; sans lui, la ligne n'apparaît pas.
  final JalonMetersStore? meters;

  /// Choix du fichier de compteurs de Jalon ; remplacé par un faux dans les tests.
  final Future<String?> Function() pickFile;

  @override
  State<HeatingPlusSection> createState() => _HeatingPlusSectionState();
}

class _HeatingPlusSectionState extends State<HeatingPlusSection> {
  var _points = const <MeterPoint>[];

  @override
  void initState() {
    super.initState();
    widget.meters?.load().then((pPoints) {
      if (mounted) {
        setState(() => _points = pPoints);
      }
    });
  }

  Future<void> _importMeters() async {
    final vMessenger = ScaffoldMessenger.of(context);
    final vTexts = AppLocalizations.of(context);
    final vText = await widget.pickFile();
    if (vText == null || !mounted) {
      return;
    }
    final vPoints = parseJalonElectricity(vText);
    if (vPoints == null || vPoints.isEmpty) {
      vMessenger.showSnackBar(SnackBar(content: Text(vTexts.plusMeterInvalid)));

      return;
    }
    await widget.meters?.save(vPoints);
    if (mounted) {
      setState(() => _points = vPoints);
    }
    vMessenger.showSnackBar(SnackBar(content: Text(vTexts.plusMeterImported(vPoints.length))));
  }

  Future<void> _enterBill(String pMonth, String pLabel) async {
    final vAmount = await showDialog<double?>(
      context: context,
      builder: (pContext) => _BillDialog(
        title: AppLocalizations.of(context).plusBillEnter(pLabel),
        initial: widget.ac.runs.bills[pMonth]?.toStringAsFixed(2) ?? '',
      ),
    );
    if (vAmount != null) {
      await widget.ac.setBill(pMonth, vAmount);
    }
  }

  Future<void> _weekend(HouseCalendar Function(HouseCalendar) pChange) async {
    await widget.plan.setCalendar(pChange(widget.plan.calendar));
  }

  @override
  Widget build(BuildContext pContext) => ListenableBuilder(
    listenable: Listenable.merge([widget.ac, widget.plan, widget.sensors]),
    builder: (pContext, _) => _content(pContext),
  );

  /// Consommation réelle du mois d'après le compteur de Jalon, avec son coût au prix du kWh saisi.
  List<Widget> _meterLines(BuildContext pContext, DateTime pMonth, String pLabel) {
    final vTexts = AppLocalizations.of(pContext);
    final vLocale = Localizations.localeOf(pContext).toString();
    final vKwh = kwhOfMonth(_points, pMonth.year, pMonth.month);
    final vPrice = widget.ac.runs.pricePerKwh;

    return [
      if (_points.isNotEmpty)
        Text(
          vKwh == null
              ? vTexts.plusMeterNone(pLabel)
              : vPrice == null
              ? vTexts.plusMeterLine(pLabel, NumberFormat('0', vLocale).format(vKwh))
              : vTexts.plusMeterLineCost(
                  pLabel,
                  NumberFormat('0', vLocale).format(vKwh),
                  NumberFormat('0.00', vLocale).format(vKwh * vPrice),
                ),
          key: const Key('plus-meter'),
        ),
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton(
          key: const Key('plus-meter-import'),
          onPressed: _importMeters,
          child: ActionLabel(Icons.file_download_outlined, vTexts.plusMeterImport),
        ),
      ),
    ];
  }

  Widget _content(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vUnits = UnitsScope.of(pContext);
    final vLocale = Localizations.localeOf(pContext).toString();
    final vMoney = NumberFormat('0.00', vLocale);
    final vTheme = Theme.of(pContext).textTheme;
    final vNow = widget.now;
    final vAc = widget.ac;
    final vSensors = widget.sensors.sensors;
    final vHosts = [for (final vUnit in vAc.units) vUnit.host];

    final vStarts = <Widget>[];
    final vScores = <Widget>[];
    for (final vRoom in widget.plan.rooms) {
      final vUnit = vAc.units.where((pUnit) => pUnit.host == vRoom.acHost);
      final vSensorName = vUnit.isEmpty ? null : vUnit.first.sensorName;
      final vSensor = vSensors.where((pSensor) => pSensor.name == vSensorName);
      if (vSensor.isEmpty) {
        continue;
      }
      final vTitle = vSensor.first.title;
      final vStart = heatingStart(
        pRoom: vRoom,
        pTime: heatingTime(vSensor.first.readings),
        pNow: vNow,
        pCalendar: widget.plan.calendar,
        pCurrentTemp: vSensor.first.last?.temp,
      );
      if (vStart != null) {
        vStarts.add(
          Text(
            vTexts.plusStartLine(
              vTitle,
              vUnits.time(vStart.startAt),
              vUnits.temp(vRoom.targets.comfort),
              vUnits.time(vStart.slotAt),
            ),
            key: Key('plus-start-$vTitle'),
          ),
        );
      }
      final vScore = comfortScore(
        pRoom: vRoom,
        pReadings: vSensor.first.readings,
        pNow: vNow,
        pCalendar: widget.plan.calendar,
      );
      if (vScore != null) {
        vScores.add(
          Text(vTexts.plusScoreLine(vTitle, vScore.percent), key: Key('plus-score-$vTitle')),
        );
      }
    }

    final vLastMonth = DateTime(vNow.year, vNow.month - 1);
    final vBillKey = monthKey(vLastMonth.year, vLastMonth.month);
    final vBillLabel = DateFormat.yMMMM(vLocale).format(vLastMonth);
    final vEstimated = acMonthCost(vAc.runs, vHosts, vLastMonth.year, vLastMonth.month);
    final vReal = billEnergy(vAc.runs.bills[vBillKey], vAc.runs.monthlyFee);
    final vCheck = billCheck(pEstimated: vEstimated, pReal: vReal);

    final vSpent = vHosts.isEmpty ? null : vAc.runs.totalCost(vHosts, vNow.day, vNow);
    final vMonth = monthEnd(pSpent: vSpent, pBudget: vAc.runs.monthlyBudget, pNow: vNow);
    final vStale = staleRunHosts(vAc.runs.logs, vNow);
    final vStaleNames = [
      for (final vUnit in vAc.units)
        if (vStale.contains(vUnit.host)) vUnit.name,
    ];
    final vDecision = weekendDecision(widget.plan.calendar, vNow);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 16),
        DashboardTitle(icon: Icons.tune, text: vTexts.plusTitle),
        const SizedBox(height: 8),
        Text(vTexts.plusStartTitle, style: vTheme.titleSmall),
        if (vStarts.isEmpty)
          Text(vTexts.plusStartNone, key: const Key('plus-start-none'))
        else
          ...vStarts,
        const SizedBox(height: 8),
        Text(vTexts.plusBillTitle, style: vTheme.titleSmall),
        if (vCheck != null) ...[
          Text(
            vTexts.plusBillLine(
              vBillLabel,
              vMoney.format(vCheck.real),
              vMoney.format(vCheck.estimated),
              '${vCheck.gap >= 0 ? '+' : '-'}${((vCheck.ratio - 1).abs() * 100).round()}',
            ),
            key: const Key('plus-bill'),
          ),
          if (vCheck.mostlyOther) Text(vTexts.plusBillOther, style: vTheme.bodySmall),
        ] else if (vEstimated == null)
          Text(vTexts.plusBillNoEstimate(vBillLabel), key: const Key('plus-bill-none')),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            key: const Key('plus-bill-enter'),
            onPressed: () => _enterBill(vBillKey, vBillLabel),
            child: ActionLabel(Icons.check, vTexts.plusBillEnter(vBillLabel)),
          ),
        ),
        if (widget.meters != null) ..._meterLines(pContext, vLastMonth, vBillLabel),
        const SizedBox(height: 8),
        Text(vTexts.plusWeekendTitle, style: vTheme.titleSmall),
        Text(
          vDecision == null ? vTexts.plusWeekendOff : vTexts.plusWeekendOn,
          key: const Key('plus-weekend'),
        ),
        Wrap(
          spacing: 8,
          children: [
            FilledButton.tonal(
              key: const Key('plus-weekend-set'),
              onPressed: () =>
                  _weekend((pCalendar) => withWeekend(pCalendar, DayOverride.rest, vNow)),
              child: ActionLabel(Icons.check, vTexts.plusWeekendSet),
            ),
            if (vDecision != null)
              OutlinedButton(
                key: const Key('plus-weekend-clear'),
                onPressed: () => _weekend((pCalendar) => withoutWeekend(pCalendar, vNow)),
                child: ActionLabel(Icons.delete_outline, vTexts.plusWeekendClear),
              ),
          ],
        ),
        if (vMonth != null) ...[
          const SizedBox(height: 8),
          Text(vTexts.plusMonthTitle, style: vTheme.titleSmall),
          Text(
            vMonth.over
                ? vTexts.plusMonthOver(vMoney.format(vMonth.budget))
                : vTexts.plusMonthLeft(
                    vMoney.format(vMonth.perDayLeft),
                    vMonth.daysLeft,
                    vMoney.format(vMonth.budget),
                  ),
            key: const Key('plus-month'),
          ),
          Text(
            vMonth.toSave > 0
                ? vTexts.plusMonthSave(vMoney.format(vMonth.toSave))
                : vTexts.plusMonthFine,
            key: const Key('plus-month-save'),
          ),
        ],
        if (vStaleNames.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(vTexts.plusStale(vStaleNames.join(', ')), key: const Key('plus-stale')),
        ],
        const SizedBox(height: 8),
        Text(vTexts.plusScoreTitle, style: vTheme.titleSmall),
        if (vScores.isEmpty)
          Text(vTexts.plusScoreNone, key: const Key('plus-score-none'))
        else
          ...vScores,
      ],
    );
  }
}

/// Saisie de la facture d'un mois. Le champ vit dans son propre état : le contrôleur n'est libéré
/// qu'avec le dialogue, après son animation de fermeture.
class _BillDialog extends StatefulWidget {
  const _BillDialog({required this.title, required this.initial});

  final String title;
  final String initial;

  @override
  State<_BillDialog> createState() => _BillDialogState();
}

class _BillDialogState extends State<_BillDialog> {
  late final TextEditingController _controller = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);

    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        key: const Key('bill-field'),
        controller: _controller,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(labelText: vTexts.plusBillField),
      ),
      actions: [
        TextButton(
          key: const Key('bill-clear'),
          onPressed: () => Navigator.pop(pContext, 0.0),
          child: ActionLabel(Icons.delete_outline, vTexts.plusBillClear),
        ),
        FilledButton(
          key: const Key('bill-save'),
          onPressed: () => Navigator.pop(
            pContext,
            double.tryParse(_controller.text.trim().replaceAll(',', '.')),
          ),
          child: ActionLabel(Icons.check, vTexts.save),
        ),
      ],
    );
  }
}
