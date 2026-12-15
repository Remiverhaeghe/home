import 'dart:convert';
import 'dart:typed_data';
import 'dashboard_title.dart';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/alert_history.dart';
import '../logic/alerts.dart';
import '../storage/background_files.dart';

/// Les dernières alertes, la plus récente en haut.
class AlertHistoryScreen extends StatefulWidget {
  const AlertHistoryScreen({
    super.key,
    required this.files,
    this.saveFile,
    this.embedded = false,
    this.clock = DateTime.now,
  });

  final BackgroundFiles files;

  /// Enregistre un fichier choisi par l'utilisateur ; sans lui, pas d'export.
  final Future<bool> Function(String pFileName, Uint8List pBytes)? saveFile;
  final DateTime Function() clock;

  /// Vrai quand l'écran est un onglet d'un écran hôte : sans barre à lui.
  final bool embedded;

  @override
  State<AlertHistoryScreen> createState() => _AlertHistoryScreenState();
}

class _AlertHistoryScreenState extends State<AlertHistoryScreen> {
  late final Future<List<AlertEntry>> _entries = widget.files.loadAlertHistory();

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vLocale = Localizations.localeOf(pContext).toString();
    final vDate = DateFormat.MMMd(vLocale).add_Hm();

    Future<void> exportCsv() async {
      final vMessenger = ScaffoldMessenger.of(pContext);
      final vSaved = await widget.saveFile!(
        'home-alertes.csv',
        Uint8List.fromList(utf8.encode(alertHistoryCsv(await _entries))),
      );
      if (vSaved) {
        vMessenger.showSnackBar(SnackBar(content: Text(vTexts.exportCsvSaved)));
      }
    }

    return Scaffold(
      appBar: widget.embedded
          ? null
          : AppBar(
              title: Text(vTexts.alertHistoryTitle),
              actions: [
                if (widget.saveFile != null)
                  IconButton(
                    key: const Key('alerts-csv'),
                    tooltip: vTexts.alertHistoryCsv,
                    icon: const Icon(Icons.table_view_outlined),
                    onPressed: exportCsv,
                  ),
              ],
            ),
      floatingActionButton: widget.embedded && widget.saveFile != null
          ? FloatingActionButton.small(
              key: const Key('alerts-csv'),
              tooltip: vTexts.alertHistoryCsv,
              onPressed: exportCsv,
              child: const Icon(Icons.table_view_outlined),
            )
          : null,
      body: FutureBuilder<List<AlertEntry>>(
        future: _entries,
        builder: (pContext, pSnapshot) {
          final vAll = pSnapshot.data ?? const <AlertEntry>[];
          final vEntries = vAll.reversed.toList();
          final vWeek = weeklyAlertCounts(vAll, widget.clock());
          if (pSnapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (vEntries.isEmpty) {
            return Center(child: Text(vTexts.alertHistoryEmpty));
          }

          return ListView(
            children: [
              if (vWeek.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      DashboardTitle(icon: Icons.date_range, text: vTexts.alertWeekTitle),
                      for (final vKind in AlertKind.values)
                        if (vWeek[vKind] != null)
                          Text(
                            vTexts.alertWeekLine(vTexts.alertKindName(vKind.name), vWeek[vKind]!),
                            key: Key('alert-week-${vKind.name}'),
                          ),
                    ],
                  ),
                ),
              for (final vEntry in vEntries)
                ListTile(
                  leading: Icon(
                    vEntry.kind == AlertKind.frost ? Icons.ac_unit : Icons.warning_amber,
                  ),
                  title: Text(vTexts.alertHistoryLine(vEntry.sensorName, vEntry.kind.name)),
                  subtitle: Text(vDate.format(vEntry.at)),
                ),
            ],
          );
        },
      ),
    );
  }
}
