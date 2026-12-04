import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../state/command_log.dart';
import '../storage/background_files.dart';
import '../storage/detail_log.dart';
import '../storage/error_log_store.dart';
import '../storage/probe_store.dart';
import '../storage/settings_journal.dart';
import 'about_detail_section.dart';
import 'about_report_section.dart';
import 'about_settings_section.dart';
import 'alert_history_screen.dart';
import 'command_history_screen.dart';
import 'error_log_view.dart';
import 'file_pickers.dart';
import 'tabbed_screen.dart';

/// Tous les journaux au même endroit, un onglet chacun : erreurs (avec le rapport de problème qui
/// rassemble le tout), réglages changés, journal détaillé, commandes et alertes. Un onglet dont la
/// source n'est pas fournie n'apparaît pas.
class LogsScreen extends StatelessWidget {
  const LogsScreen({
    super.key,
    required this.log,
    required this.saveFile,
    this.settingsJournal,
    this.detail,
    this.commandLog,
    this.files,
    this.probes,
    this.names = const {},
  });

  final ErrorLogStore log;
  final FileSaver saveFile;
  final SettingsJournal? settingsJournal;
  final DetailLog? detail;
  final CommandLog? commandLog;
  final BackgroundFiles? files;
  final ProbeStore? probes;

  /// Adresses masquées des appareils et le nom que l'historique des commandes leur donne.
  final Map<String, String> names;

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);

    Widget page(List<Widget> pChildren) =>
        ListView(padding: const EdgeInsets.all(16), children: pChildren);

    return TabbedScreen(
      title: vTexts.logsOpen,
      tabs: [
        (
          vTexts.logsTabErrors,
          page([
            ErrorLogView(log: log, saveFile: saveFile),
            if (files case final BackgroundFiles vFiles) ...[
              const SizedBox(height: 24),
              AboutReportSection(
                files: vFiles,
                log: log,
                saveFile: saveFile,
                detail: detail,
                probes: probes,
              ),
            ],
          ]),
        ),
        if (settingsJournal case final SettingsJournal vJournal)
          (vTexts.logsTabSettings, page([AboutSettingsSection(journal: vJournal)])),
        if (detail case final DetailLog vDetail)
          (vTexts.logsTabDetail, page([AboutDetailSection(detail: vDetail, saveFile: saveFile)])),
        if (commandLog case final CommandLog vCommands)
          (
            vTexts.tabCommands,
            CommandHistoryScreen(log: vCommands, names: names, embedded: true),
          ),
        if (files case final BackgroundFiles vFiles)
          (
            vTexts.logsTabAlerts,
            AlertHistoryScreen(files: vFiles, saveFile: saveFile, embedded: true),
          ),
      ],
    );
  }
}
