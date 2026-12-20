import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../background/background_control.dart';
import '../ble/tp357_link.dart';
import '../l10n/gen/app_localizations.dart';
import '../logic/house.dart';
import '../logic/house_health.dart';
import '../logic/read_health.dart';
import '../logic/reading.dart';
import '../logic/response_times.dart';
import '../state/sensors_controller.dart';
import '../storage/background_files.dart';
import '../storage/detail_log.dart';
import 'action_label.dart';
import 'help_button.dart';
import 'key_tiles.dart';
import 'level_style.dart';
import 'backup_status_section.dart';
import 'battery_icon.dart';
import 'gap_fill_section.dart';
import 'history_tries_section.dart';
import 'signal_section.dart';
import 'range_test_section.dart';
import 'reading_gaps_section.dart';
import 'response_times_section.dart';
import 'screen_frame.dart';
import 'theme.dart';
import 'expandable_text.dart';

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
    this.house,
    this.controller,
    this.detail,
    this.clock = DateTime.now,
  });

  final BackgroundFiles files;
  final BackgroundControl? background;

  /// Liaison Bluetooth du test de portée ; sans elle, le test n'apparaît pas.
  final Tp357Link? link;

  /// Contrôleur des capteurs : avec lui et la liaison, l'écran propose de combler les trous par
  /// l'historique du capteur.
  final SensorsController? controller;

  /// Capteurs, pour la carte des trous de relevé.
  final List<Sensor> sensors;

  /// Maison : la section Signal réunit les capteurs par pièce.
  final House? house;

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
              if (widget.link != null && widget.controller != null)
                GapFillSection(
                  files: widget.files,
                  link: widget.link!,
                  controller: widget.controller!,
                  clock: widget.clock,
                ),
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
                        subtitle: vIgnoring
                            ? null
                            : ExpandableText(vTexts.readingHealthBatteryHint),
                        trailing: vIgnoring
                            ? null
                            : FilledButton.tonal(
                                key: const Key('battery-allow'),
                                onPressed: _allow,
                                child: ActionLabel(Icons.check, vTexts.readingHealthBatteryAllow),
                              ),
                      ),
                    );
                  },
                ),
              SignalSection(files: widget.files, house: widget.house, clock: widget.clock),
              HistoryTriesSection(files: widget.files, clock: widget.clock),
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
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(vEntry.key),
                            subtitle: switch (_alert(vTexts, vEntry.value, vNow)) {
                              final String vAlert => Text(
                                vAlert,
                                style: TextStyle(color: _qualityColor(pContext, vEntry.value)),
                              ),
                              null => null,
                            },
                            trailing: SensorBatteryIcon(files: widget.files, name: vEntry.key),
                            leading: _badge(
                              _qualityIcon(vEntry.value),
                              _qualityColor(pContext, vEntry.value),
                            ),
                          ),
                          KeyTileGrid(
                            tiles: _tiles(
                              pContext,
                              vTexts,
                              vLocale,
                              vEntry.key,
                              vEntry.value,
                              vNow,
                            ),
                          ),
                        ],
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
    final vStyle = levelStyle(pContext, levelOfHealth(vSummary.level));

    final vResets = pHealth.resetsOver(7, widget.clock());

    return Card(
      key: const Key('health-summary'),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _badge(vStyle.icon, vStyle.color),
            const SizedBox(width: 12),
            Expanded(
              child: KeyTileGrid(
                tiles: [
                  KeyTile(
                    icon: Icons.sensors,
                    label: pTexts.tileAnswering,
                    value: pTexts.tileOutOf(vSummary.answering, vSummary.total),
                    detail: pTexts.tileWithinHour,
                    color: vStyle.color,
                    valueKey: const Key('health-answering'),
                  ),
                  if (vRate != null)
                    KeyTile(
                      icon: Icons.check_circle_outline,
                      label: pTexts.tileToday,
                      value: '${(vRate * 100).round()} %',
                      detail: pTexts.tileReadsOk,
                      color: vStyle.color,
                      valueKey: const Key('health-today'),
                    ),
                  if (vResets > 0)
                    KeyTile(
                      icon: Icons.restart_alt,
                      label: pTexts.tileResets,
                      value: '$vResets',
                      detail: pTexts.tileResetsDetail(pHealth.resetsToday(widget.clock())),
                      color: HomeColors.of(pContext).warning,
                      valueKey: const Key('health-resets'),
                    ),
                ],
              ),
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

  /// La phrase d'alerte d'un capteur, quand il y en a une : injoignable, liaison fragile ou tours
  /// manqués d'affilée.
  String? _alert(AppLocalizations pTexts, SensorHealth pHealth, DateTime pNow) {
    final vParts = [
      switch (linkQuality(pHealth, pNow)) {
        LinkQuality.lost => pTexts.readingHealthLinkLost(pHealth.streak),
        LinkQuality.fragile => pTexts.readingHealthLinkFragile,
        _ => null,
      },
      if (pHealth.streak > 0) pTexts.readingHealthStreak(pHealth.streak),
    ].nonNulls;

    return vParts.isEmpty ? null : vParts.join(' · ');
  }

  /// Les chiffres d'un capteur : dernier relevé réussi, réussite sur 7 jours, tours du jour.
  List<KeyTile> _tiles(
    BuildContext pContext,
    AppLocalizations pTexts,
    String pLocale,
    String pName,
    SensorHealth pHealth,
    DateTime pNow,
  ) {
    final vColors = HomeColors.of(pContext);
    final vLastOk = pHealth.lastOk;
    final vRate = pHealth.rateOver(7, pNow);
    final vToday = pHealth.today(pNow);

    return [
      KeyTile(
        icon: Icons.schedule,
        label: pTexts.tileLastOk,
        value: vLastOk == null ? pTexts.tileNever : DateFormat.Hm(pLocale).format(vLastOk),
        detail: vLastOk == null ? pTexts.tileNoReadOk : DateFormat.yMMMd(pLocale).format(vLastOk),
        color: vLastOk == null ? vColors.warning : vColors.good,
        valueKey: Key('health-last-$pName'),
      ),
      if (vRate != null)
        KeyTile(
          icon: Icons.percent,
          label: pTexts.tileSuccess7,
          value: '${(vRate * 100).round()} %',
          color: vRate >= 0.8 ? vColors.good : vColors.warning,
          valueKey: Key('health-rate-$pName'),
        ),
      if (vToday.total > 0)
        KeyTile(
          icon: Icons.today,
          label: pTexts.tileToday,
          value: pTexts.tileOkMissed(vToday.ok, vToday.missed),
          detail: vToday.away > 0 ? pTexts.tileAway(vToday.away) : null,
          color: vToday.missed == 0 ? vColors.good : vColors.warning,
          valueKey: Key('health-today-$pName'),
        ),
    ];
  }
}
