import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../l10n/gen/app_localizations.dart';
import '../logic/error_log.dart';
import '../logic/release_notes.dart';
import '../state/access_controls.dart';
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
import 'about_report_section.dart';
import 'about_settings_section.dart';
import 'about_storage_section.dart';
import 'dashboard_title.dart';
import 'entry_card.dart';
import 'theme.dart';
import 'error_log_view.dart';

/// À propos : version de l'appli et journal des erreurs, que l'on peut enregistrer dans un fichier
/// pour le joindre à un signalement. Rien n'est envoyé nulle part.
class AboutScreen extends StatefulWidget {
  const AboutScreen({
    super.key,
    required this.log,
    required this.saveFile,
    this.detail,
    this.files,
    this.probes,
    this.settingsJournal,
    this.access,
    this.showSettings = true,
    this.logs,
    this.loadChangelog = _bundledChangelog,
  });

  final ErrorLogStore log;

  /// Journal détaillé ; sans lui, la section n'apparaît pas.
  final DetailLog? detail;

  /// Fichiers partagés avec le service ; sans eux, pas de rapport de problème.
  final BackgroundFiles? files;

  /// Journal des sondes, dont le rapport de problème résume l'état.
  final ProbeStore? probes;

  /// Journal des réglages changés ; sans lui, la section n'apparaît pas.
  final SettingsJournal? settingsJournal;

  /// Code d'accès et lecture seule ; sans eux, la section n'apparaît pas.
  final AccessControls? access;

  /// Réglages (service, échange, accès, journaux) montrés ici ; faux quand l'onglet Réglages les porte.
  final bool showSettings;

  /// Écran des journaux ; quand il est fourni, À propos n'en porte plus qu'une entrée vers lui.
  final WidgetBuilder? logs;

  /// Lit le CHANGELOG livré avec l'appli ; remplacé dans les tests.
  final Future<String> Function() loadChangelog;

  /// Enregistre un fichier choisi par l'utilisateur ; renvoie false s'il renonce.
  final Future<bool> Function(String pFileName, Uint8List pBytes) saveFile;

  @override
  State<AboutScreen> createState() => _AboutScreenState();
}

class _AboutScreenState extends State<AboutScreen> {
  late final Future<ReleaseNotes> _notes = _readNotes();

  Future<ReleaseNotes> _readNotes() async {
    try {
      return latestReleaseNotes(await widget.loadChangelog());
    } on Object {
      return const ReleaseNotes(title: '', sections: {});
    }
  }

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);

    return Scaffold(
      appBar: AppBar(title: Text(vTexts.aboutTitle)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: HomeColors.of(pContext).temperature.withValues(alpha: 0.18),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Icons.home, color: HomeColors.of(pContext).temperature),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          vTexts.aboutVersion(appVersion),
                          style: Theme.of(pContext).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 4),
                        Text(vTexts.aboutPrivacy),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          FutureBuilder<ReleaseNotes>(
            future: _notes,
            builder: (pContext, pNotes) => _NotesSection(notes: pNotes.data),
          ),
          if (widget.logs case final WidgetBuilder vLogs)
            EntryCard(
              key: const Key('about-logs'),
              icon: Icons.receipt_long_outlined,
              color: HomeColors.of(pContext).warning,
              title: vTexts.logsOpen,
              subtitle: vTexts.logsHint,
              onTap: () => Navigator.of(pContext).push(MaterialPageRoute<void>(builder: vLogs)),
            )
          else
            ErrorLogView(log: widget.log, saveFile: widget.saveFile),
          if (widget.files case final BackgroundFiles vFiles) ...[
            if (widget.showSettings) ...[
              const SizedBox(height: 24),
              AboutModeSection(files: vFiles, detail: widget.detail),
              AboutRecoverySection(files: vFiles),
              const SizedBox(height: 24),
              AboutExchangeSection(files: vFiles, detail: widget.detail),
            ],
            const SizedBox(height: 24),
            AboutStorageSection(files: vFiles),
            if (widget.logs == null) ...[
              const SizedBox(height: 24),
              AboutReportSection(
                files: vFiles,
                log: widget.log,
                saveFile: widget.saveFile,
                detail: widget.detail,
                probes: widget.probes,
              ),
            ],
          ],
          if (widget.showSettings)
            if (widget.access case final AccessControls vAccess) ...[
              const SizedBox(height: 24),
              AboutAccessSection(access: vAccess),
            ],
          if (widget.showSettings && widget.logs == null)
            if (widget.settingsJournal case final SettingsJournal vJournal) ...[
              const SizedBox(height: 24),
              AboutSettingsSection(journal: vJournal),
            ],
          if (widget.showSettings && widget.logs == null)
            if (widget.detail case final DetailLog vDetail) ...[
              const SizedBox(height: 24),
              AboutDetailSection(detail: vDetail, saveFile: widget.saveFile),
            ],
        ],
      ),
    );
  }
}

Future<String> _bundledChangelog() => rootBundle.loadString('CHANGELOG.md');

/// Nouveautés de la version, repliées par défaut : le CHANGELOG livré avec l'appli.
class _NotesSection extends StatelessWidget {
  const _NotesSection({required this.notes});

  final ReleaseNotes? notes;

  @override
  Widget build(BuildContext pContext) {
    final vNotes = notes;
    if (vNotes == null || vNotes.isEmpty) {
      return const SizedBox.shrink();
    }
    final vTexts = AppLocalizations.of(pContext);

    return ExpansionTile(
      tilePadding: EdgeInsets.zero,
      title: DashboardTitle(icon: Icons.new_releases_outlined, text: vTexts.aboutNotesTitle),
      subtitle: Text(vNotes.title),
      children: [
        for (final vEntry in vNotes.sections.entries)
          if (vEntry.value.isNotEmpty) ...[
            Align(
              alignment: Alignment.centerLeft,
              child: Padding(
                padding: const EdgeInsets.only(top: 8, bottom: 4),
                child: Text(vEntry.key, style: Theme.of(pContext).textTheme.titleSmall),
              ),
            ),
            for (final vLine in vEntry.value)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 6, right: 8),
                      child: Icon(
                        Icons.circle,
                        size: 6,
                        color: Theme.of(pContext).colorScheme.primary,
                      ),
                    ),
                    Expanded(child: Text(vLine)),
                  ],
                ),
              ),
          ],
      ],
    );
  }
}
