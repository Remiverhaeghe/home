import 'dart:convert';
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

  /// Lit le CHANGELOG livré avec l'appli ; remplacé dans les tests.
  final Future<String> Function() loadChangelog;

  /// Enregistre un fichier choisi par l'utilisateur ; renvoie false s'il renonce.
  final Future<bool> Function(String pFileName, Uint8List pBytes) saveFile;

  @override
  State<AboutScreen> createState() => _AboutScreenState();
}

class _AboutScreenState extends State<AboutScreen> {
  late Future<String> _text = widget.log.read();
  late final Future<ReleaseNotes> _notes = _readNotes();

  Future<ReleaseNotes> _readNotes() async {
    try {
      return latestReleaseNotes(await widget.loadChangelog());
    } on Object {
      return const ReleaseNotes(title: '', sections: {});
    }
  }

  Future<void> _save(String pText) async {
    final vTexts = AppLocalizations.of(context);
    final vMessenger = ScaffoldMessenger.of(context);
    final vSaved = await widget.saveFile(
      'home-journal.txt',
      Uint8List.fromList(utf8.encode(withVersionHeader(pText))),
    );
    if (vSaved) {
      vMessenger.showSnackBar(SnackBar(content: Text(vTexts.aboutSaved)));
    }
  }

  Future<void> _clear() async {
    await widget.log.clear();
    setState(() {
      _text = widget.log.read();
    });
  }

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);

    return Scaffold(
      appBar: AppBar(title: Text(vTexts.aboutTitle)),
      body: FutureBuilder<String>(
        future: _text,
        builder: (pContext, pSnapshot) {
          final vText = pSnapshot.data ?? '';

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                vTexts.aboutVersion(appVersion),
                style: Theme.of(pContext).textTheme.titleMedium,
              ),
              const SizedBox(height: 4),
              Text(vTexts.aboutPrivacy),
              const SizedBox(height: 16),
              FutureBuilder<ReleaseNotes>(
                future: _notes,
                builder: (pContext, pNotes) => _NotesSection(notes: pNotes.data),
              ),
              Text(vTexts.aboutLogTitle, style: Theme.of(pContext).textTheme.titleMedium),
              const SizedBox(height: 8),
              if (vText.isEmpty)
                Text(vTexts.aboutLogEmpty)
              else ...[
                SelectableText(
                  vText,
                  style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  children: [
                    FilledButton.icon(
                      onPressed: () => _save(vText),
                      icon: const Icon(Icons.ios_share),
                      label: Text(vTexts.aboutSave),
                    ),
                    OutlinedButton(onPressed: _clear, child: Text(vTexts.aboutClear)),
                  ],
                ),
              ],
              if (widget.files case final BackgroundFiles vFiles) ...[
                if (widget.showSettings) ...[
                  const SizedBox(height: 24),
                  AboutModeSection(files: vFiles, detail: widget.detail),
                  AboutRecoverySection(files: vFiles),
                  const SizedBox(height: 24),
                  AboutExchangeSection(files: vFiles, detail: widget.detail),
                ],
                const SizedBox(height: 24),
                AboutReportSection(
                  files: vFiles,
                  log: widget.log,
                  saveFile: widget.saveFile,
                  detail: widget.detail,
                  probes: widget.probes,
                ),
              ],
              if (widget.showSettings)
                if (widget.access case final AccessControls vAccess) ...[
                  const SizedBox(height: 24),
                  AboutAccessSection(access: vAccess),
                ],
              if (widget.showSettings)
                if (widget.settingsJournal case final SettingsJournal vJournal) ...[
                  const SizedBox(height: 24),
                  AboutSettingsSection(journal: vJournal),
                ],
              if (widget.showSettings)
                if (widget.detail case final DetailLog vDetail) ...[
                  const SizedBox(height: 24),
                  AboutDetailSection(detail: vDetail, saveFile: widget.saveFile),
                ],
            ],
          );
        },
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
      title: Text(vTexts.aboutNotesTitle, style: Theme.of(pContext).textTheme.titleMedium),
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
                    const Text('• '),
                    Expanded(child: Text(vLine)),
                  ],
                ),
              ),
          ],
      ],
    );
  }
}
