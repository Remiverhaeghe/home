import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/alerts.dart';
import '../logic/house_timeline.dart';
import '../logic/journal_filter.dart';
import '../logic/site_journal.dart';
import '../logic/units_text.dart';
import '../state/drying_controller.dart';
import '../state/notes_controller.dart';
import '../storage/background_files.dart';
import '../storage/detail_log.dart';
import 'screen_frame.dart';
import 'theme.dart';
import 'units_scope.dart';

/// Chronologie de la maison : alertes, commandes envoyées, étapes du poêle et rôle de l'appareil
/// sur une seule liste, le plus récent en haut, avec un filtre par sorte d'événement.
class HouseTimelineScreen extends StatefulWidget {
  const HouseTimelineScreen({
    super.key,
    this.embedded = false,
    required this.files,
    this.detail,
    this.names = const {},
    this.notes,
    this.drying,
  });

  final BackgroundFiles files;

  /// Journal détaillé, d'où viennent les commandes ; sans lui, seules les alertes apparaissent.
  final DetailLog? detail;

  /// Adresses masquées du journal (`192.168.x.20`) et le nom que l'écran leur donne.
  final Map<String, String> names;

  /// Notes de pièce et suivis de séchage ; sans eux, ils n'apparaissent pas.
  final NotesController? notes;
  final DryingController? drying;

  /// Vrai quand l'écran est un onglet d'un écran hôte : sans barre à lui.
  final bool embedded;

  @override
  State<HouseTimelineScreen> createState() => _HouseTimelineScreenState();
}

class _HouseTimelineScreenState extends State<HouseTimelineScreen> {
  late Future<List<TimelineEvent>> _events = _load();
  final _kinds = <TimelineKind>{};

  Future<List<TimelineEvent>> _load() async => houseTimeline(
    alerts: await widget.files.loadAlertHistory(),
    journal: parseJournal(await widget.detail?.read() ?? ''),
    notes: widget.notes?.notes ?? const [],
    drying: widget.drying?.watched ?? const {},
  );

  String _named(String pText) {
    var rText = pText;
    for (final vEntry in widget.names.entries) {
      rText = rText.replaceAll(vEntry.key, vEntry.value);
    }

    return rText;
  }

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vLocale = Localizations.localeOf(pContext).toString();

    return screenFrame(
      embedded: widget.embedded,
      appBar: AppBar(
        title: Text(vTexts.timelineTitle),
        actions: [
          IconButton(
            tooltip: vTexts.readingHealthRefresh,
            icon: const Icon(Icons.refresh),
            onPressed: () => setState(() {
              _events = _load();
            }),
          ),
        ],
      ),
      body: FutureBuilder<List<TimelineEvent>>(
        future: _events,
        builder: (pContext, pSnapshot) {
          if (pSnapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          final vAll = pSnapshot.data ?? const <TimelineEvent>[];
          if (vAll.isEmpty) {
            return Padding(
              padding: const EdgeInsets.all(24),
              child: Center(child: Text(vTexts.timelineEmpty)),
            );
          }
          final vShown = [
            for (final vEvent in vAll)
              if (_kinds.isEmpty || _kinds.contains(vEvent.kind)) vEvent,
          ];

          return ListView(
            padding: const EdgeInsets.symmetric(vertical: 8),
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Wrap(
                  spacing: 8,
                  children: [
                    for (final vKind in TimelineKind.values)
                      FilterChip(
                        key: Key('timeline-kind-${vKind.name}'),
                        label: Text(_kindName(vTexts, vKind)),
                        selected: _kinds.contains(vKind),
                        onSelected: (pOn) => setState(() {
                          if (pOn) {
                            _kinds.add(vKind);
                          } else {
                            _kinds.remove(vKind);
                          }
                        }),
                      ),
                  ],
                ),
              ),
              for (var vIndex = 0; vIndex < vShown.length; vIndex++) ...[
                if (vIndex == 0 || !_sameDay(vShown[vIndex - 1].at, vShown[vIndex].at))
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                    child: Text(
                      DateFormat.yMMMEd(vLocale).format(vShown[vIndex].at),
                      style: Theme.of(pContext).textTheme.titleSmall,
                    ),
                  ),
                ListTile(
                  dense: true,
                  leading: _badge(pContext, vShown[vIndex]),
                  title: Text(
                    localizeTemperatures(_title(vTexts, vShown[vIndex]), UnitsScope.of(pContext)),
                  ),
                  trailing: Text(DateFormat.Hm(vLocale).format(vShown[vIndex].at)),
                ),
              ],
              if (vShown.isEmpty)
                Padding(padding: const EdgeInsets.all(16), child: Text(vTexts.timelineNone)),
            ],
          );
        },
      ),
    );
  }

  /// Icône dans une pastille teintée selon le genre d'événement.
  Widget _badge(BuildContext pContext, TimelineEvent pEvent) {
    final vColors = HomeColors.of(pContext);
    final vColor = switch (pEvent.kind) {
      TimelineKind.alert => vColors.warning,
      TimelineKind.command => vColors.temperature,
      TimelineKind.mode => vColors.humidity,
      _ => vColors.good,
    };

    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(color: vColor.withValues(alpha: 0.18), shape: BoxShape.circle),
      child: Icon(_icon(pEvent), size: 20, color: vColor),
    );
  }

  bool _sameDay(DateTime pA, DateTime pB) =>
      pA.year == pB.year && pA.month == pB.month && pA.day == pB.day;

  String _title(AppLocalizations pTexts, TimelineEvent pEvent) {
    final vAlert = pEvent.alert;
    final vSite = pEvent.site;
    if (vSite != null) {
      return vSite.kind == SiteKind.drying
          ? '${vSite.room} : ${pTexts.siteJournalDrying}'
          : '${vSite.room} : ${vSite.text}';
    }

    return vAlert == null
        ? _named(pEvent.text)
        : pTexts.alertHistoryLine(vAlert.sensorName, vAlert.kind.name);
  }

  String _kindName(AppLocalizations pTexts, TimelineKind pKind) => switch (pKind) {
    TimelineKind.alert => pTexts.timelineKindAlert,
    TimelineKind.command => pTexts.timelineKindCommand,
    TimelineKind.stage => pTexts.timelineKindStage,
    TimelineKind.mode => pTexts.timelineKindMode,
    TimelineKind.site => pTexts.timelineKindSite,
  };

  IconData _icon(TimelineEvent pEvent) => switch (pEvent.kind) {
    TimelineKind.alert =>
      pEvent.alert?.kind == AlertKind.frost ? Icons.ac_unit : Icons.warning_amber,
    TimelineKind.command => Icons.touch_app_outlined,
    TimelineKind.stage => Icons.local_fire_department_outlined,
    TimelineKind.mode => Icons.devices_other,
    TimelineKind.site => Icons.construction_outlined,
  };
}
