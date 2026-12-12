import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../background/background_control.dart';
import '../ble/tp357_link.dart';
import '../l10n/gen/app_localizations.dart';
import '../logic/battery_notes.dart';
import '../logic/house_health.dart';
import '../logic/tp357.dart' show Tp357Battery;
import '../logic/read_health.dart';
import '../logic/reading.dart';
import '../logic/response_times.dart';
import '../storage/background_files.dart';
import '../storage/detail_log.dart';
import 'help_button.dart';
import 'backup_status_section.dart';
import 'range_test_section.dart';
import 'reading_gaps_section.dart';
import 'response_times_section.dart';
import 'screen_frame.dart';
import 'theme.dart';

/// Santé du relevé en arrière-plan : pour chaque capteur suivi, le dernier relevé, les tours
/// manqués d'affilée et la part de tours réussis, et l'exemption de l'économie de batterie.
class ReadingHealthScreen extends StatefulWidget {
  const ReadingHealthScreen({
    super.key,
    this.embedded = false,
    required this.files,
    this.background,
    this.link,
    this.sensors = const [],
    this.detail,
    this.clock = DateTime.now,
  });

  final BackgroundFiles files;
  final BackgroundControl? background;

  /// Liaison Bluetooth du test de portée ; sans elle, le test n'apparaît pas.
  final Tp357Link? link;

  /// Capteurs, pour la carte des trous de relevé.
  final List<Sensor> sensors;

  /// Journal détaillé, où la carte des trous cherche la cause d'un trou.
  final DetailLog? detail;
  final DateTime Function() clock;

  /// Vrai quand l'écran est un onglet d'un écran hôte : sans barre à lui.
  final bool embedded;

  @override
  State<ReadingHealthScreen> createState() => _ReadingHealthScreenState();
}

class _ReadingHealthScreenState extends State<ReadingHealthScreen> {
  late Future<ReadHealth> _health = widget.files.loadHealth();
  late Future<List<ResponseSample>> _responses = widget.files.loadResponses();
  late Future<String> _journal = widget.detail?.read() ?? Future.value('');
  late Future<Map<String, BatteryNote>> _batteries = widget.files.loadBatteries();
  late Future<bool>? _battery = widget.background?.isIgnoringBatteryOptimizations();

  int _interval = defaultReadInterval;

  @override
  void initState() {
    super.initState();
    widget.files.readIntervalMinutes().then((pMinutes) {
      if (mounted) {
        setState(() => _interval = pMinutes);
      }
    });
  }

  Future<void> _setInterval(int? pMinutes) async {
    if (pMinutes == null) {
      return;
    }
    setState(() => _interval = pMinutes);
    await widget.files.setReadIntervalMinutes(pMinutes);
  }

  void _reload() {
    setState(() {
      _health = widget.files.loadHealth();
      _responses = widget.files.loadResponses();
      _journal = widget.detail?.read() ?? Future.value('');
      _battery = widget.background?.isIgnoringBatteryOptimizations();
    });
  }

  Future<void> _allow() async {
    await widget.background?.requestIgnoreBatteryOptimizations();
    if (mounted) {
      _reload();
    }
  }

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vLocale = Localizations.localeOf(pContext).toString();
    final vNow = widget.clock();

    return screenFrame(
      embedded: widget.embedded,
      appBar: AppBar(
        title: Text(vTexts.readingHealthTitle),
        actions: [
          const HelpButton(topic: HelpTopic.reading),
          IconButton(
            tooltip: vTexts.readingHealthRefresh,
            icon: const Icon(Icons.refresh),
            onPressed: _reload,
          ),
        ],
      ),
      body: FutureBuilder<ReadHealth>(
        future: _health,
        builder: (pContext, pSnapshot) {
          final vHealth = pSnapshot.data;
          if (vHealth == null) {
            return const Center(child: CircularProgressIndicator());
          }

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (vHealth.sensors.isNotEmpty) _summaryCard(pContext, vTexts, vHealth, vNow),
              BackupStatusSection(files: widget.files, clock: widget.clock),
              if (widget.link != null) ...[
                RangeTestSection(files: widget.files, link: widget.link!),
                const SizedBox(height: 8),
              ],
              Card(
                child: ListTile(
                  title: Text(vTexts.readingIntervalTitle),
                  subtitle: Text(vTexts.readingIntervalHint),
                  trailing: DropdownButton<int>(
                    key: const Key('read-interval'),
                    value: readIntervalChoices.contains(_interval) ? _interval : null,
                    items: [
                      for (final vChoice in readIntervalChoices)
                        DropdownMenuItem(
                          value: vChoice,
                          child: Text(
                            vChoice == autoReadInterval
                                ? vTexts.readingIntervalAuto
                                : vTexts.readingIntervalValue(vChoice),
                          ),
                        ),
                    ],
                    onChanged: _setInterval,
                  ),
                ),
              ),
              if (_battery != null)
                FutureBuilder<bool>(
                  future: _battery,
                  builder: (pContext, pBattery) {
                    final vIgnoring = pBattery.data;
                    if (vIgnoring == null) {
                      return const SizedBox.shrink();
                    }

                    return Card(
                      child: ListTile(
                        leading: Icon(vIgnoring ? Icons.battery_full : Icons.battery_alert),
                        title: Text(
                          vIgnoring
                              ? vTexts.readingHealthBatteryFree
                              : vTexts.readingHealthBatteryLimited,
                        ),
                        subtitle: vIgnoring ? null : Text(vTexts.readingHealthBatteryHint),
                        trailing: vIgnoring
                            ? null
                            : FilledButton.tonal(
                                key: const Key('battery-allow'),
                                onPressed: _allow,
                                child: Text(vTexts.readingHealthBatteryAllow),
                              ),
                      ),
                    );
                  },
                ),
              ResponseTimesSection(samples: _responses, now: vNow),
              FutureBuilder<String>(
                future: _journal,
                builder: (pContext, pJournal) => ReadingGapsSection(
                  sensors: widget.sensors,
                  now: vNow,
                  journal: pJournal.data ?? '',
                ),
              ),
              if (vHealth.sensors.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: Text(vTexts.readingHealthEmpty),
                )
              else
                for (final vEntry in vHealth.sensors.entries)
                  Card(
                    child: ListTile(
                      title: Text(vEntry.key),
                      subtitle: FutureBuilder<Map<String, BatteryNote>>(
                        future: _batteries,
                        builder: (pContext, pNotes) {
                          final vNote = pNotes.data?[vEntry.key];

                          return Text(
                            [
                              ..._lines(vTexts, vLocale, vEntry.value, vNow),
                              if (vNote != null)
                                vTexts.healthBattery(
                                  switch (vNote.level) {
                                    Tp357Battery.full => vTexts.batteryFull,
                                    Tp357Battery.medium => vTexts.batteryMedium,
                                    Tp357Battery.low => vTexts.batteryLow,
                                  },
                                  DateFormat.MMMd(vLocale).add_Hm().format(vNote.at),
                                ),
                            ].join('\n'),
                            key: Key('health-battery-${vEntry.key}'),
                          );
                        },
                      ),
                      isThreeLine: true,
                      leading: _badge(
                        _qualityIcon(vEntry.value),
                        _qualityColor(pContext, vEntry.value),
                      ),
                    ),
                  ),
            ],
          );
        },
      ),
    );
  }

  /// « Tout marche ? » en une carte : capteurs qui répondent et lectures réussies du jour.
  Widget _summaryCard(
    BuildContext pContext,
    AppLocalizations pTexts,
    ReadHealth pHealth,
    DateTime pNow,
  ) {
    final vSummary = summarizeHealth(pHealth, pNow);
    final vRate = vSummary.todayRate;
    final vIcon = switch (vSummary.level) {
      HealthLevel.ok => Icons.check_circle_outline,
      HealthLevel.warn => Icons.warning_amber_outlined,
      HealthLevel.bad => Icons.error_outline,
    };

    final vColors = HomeColors.of(pContext);
    final vColor = switch (vSummary.level) {
      HealthLevel.ok => vColors.good,
      HealthLevel.warn => vColors.warning,
      HealthLevel.bad => Theme.of(pContext).colorScheme.error,
    };

    return Card(
      key: const Key('health-summary'),
      child: ListTile(
        leading: _badge(vIcon, vColor),
        title: Text(pTexts.healthSensors(vSummary.answering, vSummary.total)),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (vRate != null) Text(pTexts.healthToday((vRate * 100).round())),
            if (pHealth.resetsOver(7, widget.clock()) > 0)
              Text(
                pTexts.healthResets(
                  pHealth.resetsOver(7, widget.clock()),
                  pHealth.resetsToday(widget.clock()),
                ),
                key: const Key('health-resets'),
              ),
          ],
        ),
      ),
    );
  }

  /// Icône dans une pastille teintée.
  Widget _badge(IconData pIcon, Color pColor) => Container(
    width: 40,
    height: 40,
    decoration: BoxDecoration(color: pColor.withValues(alpha: 0.18), shape: BoxShape.circle),
    child: Icon(pIcon, size: 22, color: pColor),
  );

  Color _qualityColor(BuildContext pContext, SensorHealth pHealth) {
    final vColors = HomeColors.of(pContext);

    return switch (linkQuality(pHealth, widget.clock())) {
      LinkQuality.lost => Theme.of(pContext).colorScheme.error,
      LinkQuality.fragile => vColors.warning,
      _ => vColors.good,
    };
  }

  IconData _qualityIcon(SensorHealth pHealth) => switch (linkQuality(pHealth, widget.clock())) {
    LinkQuality.lost => Icons.signal_cellular_off,
    LinkQuality.fragile => Icons.signal_cellular_alt_2_bar,
    _ => Icons.signal_cellular_alt,
  };

  List<String> _lines(
    AppLocalizations pTexts,
    String pLocale,
    SensorHealth pHealth,
    DateTime pNow,
  ) {
    final vLastOk = pHealth.lastOk;
    final vRate = pHealth.rateOver(7, pNow);
    final vToday = pHealth.today(pNow);

    final vQuality = linkQuality(pHealth, pNow);

    return [
      if (vQuality == LinkQuality.lost) pTexts.readingHealthLinkLost(pHealth.streak),
      if (vQuality == LinkQuality.fragile) pTexts.readingHealthLinkFragile,
      vLastOk == null
          ? pTexts.readingHealthNeverOk
          : pTexts.readingHealthLastOk(DateFormat.yMMMd(pLocale).add_Hm().format(vLastOk)),
      if (pHealth.streak > 0) pTexts.readingHealthStreak(pHealth.streak),
      if (vRate != null) pTexts.readingHealthRate((vRate * 100).round()),
      if (vToday.total > 0) pTexts.readingHealthToday(vToday.ok, vToday.missed),
    ];
  }
}
