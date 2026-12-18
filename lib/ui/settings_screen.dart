import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../state/access_controls.dart';
import '../state/window_rules_controller.dart';
import '../storage/background_files.dart';
import '../storage/detail_log.dart';
import '../storage/error_log_store.dart';
import '../storage/probe_store.dart';
import '../storage/settings_journal.dart';
import 'about_access_section.dart';
import 'about_detail_section.dart';
import 'about_exchange_section.dart';
import 'about_mode_section.dart';
import 'about_recovery_section.dart';
import 'about_screen.dart';
import 'entry_card.dart';
import 'theme.dart';
import 'about_settings_section.dart';
import 'window_rules_section.dart';
import '../net/gateway_link.dart';
import '../storage/gateway_store.dart';
import 'gateway_section.dart';

/// Onglet Réglages : tout ce qui se règle (service de relevé, échange, accès, journal des réglages,
/// journal détaillé). « À propos » ne garde que la version, les nouveautés et le rapport.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({
    super.key,
    required this.saveFile,
    this.errorLog,
    this.detail,
    this.files,
    this.probes,
    this.settingsJournal,
    this.access,
    this.windowRules,
    this.logs,
    this.gatewayStore,
    this.gatewayLink,
  });

  final Future<bool> Function(String pFileName, Uint8List pBytes) saveFile;
  final ErrorLogStore? errorLog;
  final DetailLog? detail;
  final BackgroundFiles? files;
  final ProbeStore? probes;
  final SettingsJournal? settingsJournal;
  final AccessControls? access;

  /// Seuils de détection d'une fenêtre ouverte ; sans lui, la section n'apparaît pas.
  final WindowRulesController? windowRules;

  /// Écran des journaux ; quand il est fourni, les journaux n'ont qu'une entrée ici.
  final WidgetBuilder? logs;

  /// Passerelle de la maison ; le fichier et le vrai lien quand ils ne sont pas fournis (tests).
  final GatewayStore? gatewayStore;
  final GatewayLink? gatewayLink;

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vLog = errorLog;

    return Scaffold(
      appBar: AppBar(title: Text(vTexts.settingsTitle)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (vLog != null)
            EntryCard(
              key: const Key('settings-about'),
              icon: Icons.info_outline,
              color: HomeColors.of(pContext).humidity,
              title: vTexts.aboutOpen,
              subtitle: vTexts.settingsAboutHint,
              onTap: () => Navigator.of(pContext).push(
                MaterialPageRoute<void>(
                  builder: (_) => AboutScreen(
                    log: vLog,
                    saveFile: saveFile,
                    detail: detail,
                    files: files,
                    probes: probes,
                    showSettings: false,
                    logs: logs,
                  ),
                ),
              ),
            ),
          if (files case final BackgroundFiles vFiles) ...[
            const SizedBox(height: 16),
            AboutModeSection(files: vFiles, detail: detail),
            AboutRecoverySection(files: vFiles),
            const SizedBox(height: 24),
            AboutExchangeSection(files: vFiles, detail: detail),
            const SizedBox(height: 24),
            GatewaySection(
              store: gatewayStore ?? FileGatewayStore.inFolder(vFiles.folder),
              link: gatewayLink ?? HttpGatewayLink(detail: detail),
            ),
          ],
          if (windowRules case final WindowRulesController vWindow) ...[
            const SizedBox(height: 24),
            WindowRulesSection(controller: vWindow),
          ],
          if (access case final AccessControls vAccess) ...[
            const SizedBox(height: 24),
            AboutAccessSection(access: vAccess),
          ],
          if (logs case final WidgetBuilder vLogs)
            EntryCard(
              key: const Key('settings-logs'),
              icon: Icons.receipt_long_outlined,
              color: HomeColors.of(pContext).warning,
              title: vTexts.logsOpen,
              subtitle: vTexts.logsHint,
              onTap: () => Navigator.of(pContext).push(MaterialPageRoute<void>(builder: vLogs)),
            )
          else ...[
            if (settingsJournal case final SettingsJournal vJournal) ...[
              const SizedBox(height: 24),
              AboutSettingsSection(journal: vJournal),
            ],
            if (detail case final DetailLog vDetail) ...[
              const SizedBox(height: 24),
              AboutDetailSection(detail: vDetail, saveFile: saveFile),
            ],
          ],
          if (files == null &&
              access == null &&
              settingsJournal == null &&
              detail == null &&
              logs == null &&
              windowRules == null)
            Text(vTexts.settingsEmpty, key: const Key('settings-empty')),
        ],
      ),
    );
  }
}
