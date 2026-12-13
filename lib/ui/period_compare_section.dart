import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/period_compare.dart';
import '../logic/reading.dart';
import 'action_label.dart';
import 'analysis_blocks.dart';
import 'theme.dart';
import 'units_scope.dart';

/// Deux périodes au choix d'un capteur, côte à côte : moyennes, extrêmes et écart. Deux raccourcis
/// (deux dernières semaines, deux derniers mois) et deux sélecteurs de dates.
class PeriodCompareSection extends StatefulWidget {
  const PeriodCompareSection({super.key, required this.readings, required this.now});

  final List<Reading> readings;
  final DateTime now;

  @override
  State<PeriodCompareSection> createState() => _PeriodCompareSectionState();
}

class _PeriodCompareSectionState extends State<PeriodCompareSection> {
  DayRange? _a;
  DayRange? _b;

  void _use((DayRange, DayRange) pRanges) => setState(() {
    _a = pRanges.$1;
    _b = pRanges.$2;
  });

  Future<DayRange?> _pick(DayRange? pCurrent) async {
    final vLast = DateTime(widget.now.year, widget.now.month, widget.now.day);
    final vFirst = widget.readings.isEmpty
        ? vLast.subtract(const Duration(days: 365))
        : DateTime(
            widget.readings.first.at.year,
            widget.readings.first.at.month,
            widget.readings.first.at.day,
          );
    final vPicked = await showDateRangePicker(
      context: context,
      firstDate: vFirst,
      lastDate: vLast,
      initialDateRange: pCurrent == null
          ? null
          : DateTimeRange(
              start: pCurrent.start,
              end: pCurrent.start.add(Duration(days: pCurrent.days - 1)),
            ),
    );

    return vPicked == null ? null : DayRange(vPicked.start, vPicked.end);
  }

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vUnits = UnitsScope.of(pContext);
    final vTheme = Theme.of(pContext).textTheme;
    final vLocale = Localizations.localeOf(pContext).toString();
    final vDate = DateFormat.yMMMd(vLocale);
    final vNumber = NumberFormat('0', vLocale);
    final vA = _a;
    final vB = _b;
    final vCompare = vA == null || vB == null ? null : comparePeriods(widget.readings, vA, vB);

    String line(String pLabel, PeriodStats pStats) => vTexts.periodCompareLine(
      pLabel,
      '${vDate.format(pStats.range.from)} – ${vDate.format(pStats.range.to)}',
      vUnits.temp(pStats.tempMean),
      vUnits.temp(pStats.tempMin),
      vUnits.temp(pStats.tempMax),
      vNumber.format(pStats.humidityMean),
    );

    final vColors = HomeColors.of(pContext);

    return AnalysisCard(
      icon: Icons.compare,
      color: vColors.humidity,
      title: vTexts.periodCompareTitle,
      children: [
        Wrap(
          spacing: 8,
          children: [
            OutlinedButton(
              key: const Key('compare-weeks'),
              onPressed: () => _use(lastTwoWeeks(widget.now)),
              child: ActionLabel(Icons.date_range, vTexts.periodCompareWeeks),
            ),
            OutlinedButton(
              key: const Key('compare-months'),
              onPressed: () => _use(lastTwoMonths(widget.now)),
              child: ActionLabel(Icons.date_range, vTexts.periodCompareMonths),
            ),
            OutlinedButton(
              key: const Key('compare-pick-a'),
              onPressed: () async {
                final vRange = await _pick(_a);
                if (vRange != null) {
                  setState(() => _a = vRange);
                }
              },
              child: Text(vTexts.periodCompareA),
            ),
            OutlinedButton(
              key: const Key('compare-pick-b'),
              onPressed: () async {
                final vRange = await _pick(_b);
                if (vRange != null) {
                  setState(() => _b = vRange);
                }
              },
              child: Text(vTexts.periodCompareB),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (vA == null || vB == null)
          Text(vTexts.periodCompareHint, key: const Key('compare-hint'))
        else if (vCompare == null)
          Text(vTexts.periodCompareNone, key: const Key('compare-none'))
        else ...[
          InfoLine(
            icon: Icons.looks_one_outlined,
            color: vColors.temperature,
            textKey: const Key('compare-a'),
            text: line('A', vCompare.a),
          ),
          InfoLine(
            icon: Icons.looks_two_outlined,
            color: vColors.humidity,
            textKey: const Key('compare-b'),
            text: line('B', vCompare.b),
          ),
          Text(
            vTexts.periodCompareChange(
              vUnits.delta(vCompare.tempChange),
              vNumber.format(vCompare.humidityChange),
            ),
            key: const Key('compare-change'),
            style: vTheme.titleSmall,
          ),
        ],
      ],
    );
  }
}
