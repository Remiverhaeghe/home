import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/journal_filter.dart';
import '../logic/reading.dart';
import '../logic/reading_gaps.dart';
import 'dashboard_title.dart';
import 'chart_legend.dart';
import 'expandable_text.dart';

/// Jours montrés par la carte des trous.
const gapsDays = 30;

/// Carte des trous de relevé : une rangée de trente cases par capteur, une par jour, pleine quand
/// le capteur a parlé toute la journée, puis le trou le plus long et sa cause quand le journal
/// détaillé la donne.
class ReadingGapsSection extends StatelessWidget {
  const ReadingGapsSection({
    super.key,
    required this.sensors,
    required this.now,
    this.journal = '',
  });

  final List<Sensor> sensors;
  final DateTime now;

  /// Texte du journal détaillé, pour chercher la cause d'un trou.
  final String journal;

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vEntries = parseJournal(journal);
    final vWithReadings = [
      for (final vSensor in sensors)
        if (vSensor.readings.isNotEmpty) vSensor,
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
          child: DashboardTitle(icon: Icons.timeline, text: vTexts.gapsTitle),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ChartLegend(
                items: [
                  LegendItem(
                    LegendMark.block,
                    vTexts.legendFullDay,
                    color: Theme.of(pContext).colorScheme.primary,
                  ),
                  LegendItem(
                    LegendMark.block,
                    vTexts.legendQuiet,
                    color: Theme.of(pContext).colorScheme.primary.withValues(alpha: 0.12),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              ExpandableText(vTexts.gapsHint, style: Theme.of(pContext).textTheme.bodySmall),
            ],
          ),
        ),
        if (vWithReadings.isEmpty)
          Padding(padding: const EdgeInsets.fromLTRB(4, 0, 4, 8), child: Text(vTexts.gapsEmpty))
        else
          for (final vSensor in vWithReadings) _SensorGaps(vSensor, now, vEntries),
      ],
    );
  }
}

class _SensorGaps extends StatelessWidget {
  const _SensorGaps(this.sensor, this.now, this.journal);

  final Sensor sensor;
  final DateTime now;
  final List<JournalEntry> journal;

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vLocale = Localizations.localeOf(pContext).toString();
    final vColor = Theme.of(pContext).colorScheme.primary;
    final vSince = now.subtract(const Duration(days: gapsDays));
    final vDays = dailyCoverage(sensor.readings, now, pDays: gapsDays);
    final vGaps = [
      for (final vGap in readingGaps(sensor.readings))
        if (!vGap.end.isBefore(vSince)) vGap,
    ];
    final vLongest = vGaps.isEmpty ? null : vGaps.first;
    final vCause = vLongest == null ? null : probableCause(journal, vLongest);
    final vSummary = vLongest == null
        ? vTexts.gapsNone
        : vTexts.gapsSummary(
            vGaps.length,
            _length(vTexts, vLongest.length),
            DateFormat.MMMd(vLocale).add_Hm().format(vLongest.start),
          );

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Semantics(
          container: true,
          label: '${sensor.title} : $vSummary',
          child: ExcludeSemantics(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(sensor.title, style: Theme.of(pContext).textTheme.titleSmall),
                const SizedBox(height: 6),
                Row(
                  key: Key('gaps-${sensor.name}'),
                  children: [
                    for (final vDay in vDays)
                      Expanded(
                        child: Tooltip(
                          message: vTexts.gapsCell(
                            DateFormat.MMMd(vLocale).format(vDay.day),
                            (vDay.fraction * 100).round(),
                          ),
                          child: Container(
                            height: 18,
                            margin: const EdgeInsets.symmetric(horizontal: 0.5),
                            decoration: BoxDecoration(
                              color: vColor.withValues(alpha: 0.12 + 0.88 * vDay.fraction),
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(vSummary),
                if (vCause != null) Text(vTexts.gapsCause(vCause)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _length(AppLocalizations pTexts, Duration pLength) {
    final vMinutes = pLength.inMinutes;

    return vMinutes < 60
        ? pTexts.gapsMinutes(vMinutes)
        : pTexts.gapsHoursMinutes(vMinutes ~/ 60, vMinutes % 60);
  }
}
