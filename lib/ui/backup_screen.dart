import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/archive_crypto.dart';
import '../logic/backup.dart';
import '../logic/backup_crypto.dart';
import '../logic/backup_health.dart';
import '../storage/backup_files.dart';
import '../storage/background_files.dart';
import 'archive_recovery_dialog.dart';
import 'auto_archive_section.dart';
import 'backup_choice_dialog.dart';
import 'backup_health_section.dart';
import 'backup_password_dialog.dart';
import 'data_purge_section.dart';
import 'data_size_section.dart';
import 'expandable_text.dart';

/// Sauvegarde et restauration de toutes les données de Home dans un seul fichier.
class BackupScreen extends StatefulWidget {
  const BackupScreen({
    super.key,
    required this.files,
    required this.pickFile,
    required this.saveFile,
    required this.onRestored,
    this.background,
    this.clock = DateTime.now,
  });

  final BackupFiles files;
  final Future<String?> Function() pickFile;
  final Future<bool> Function(String pFileName, Uint8List pBytes) saveFile;

  /// Relit toutes les données une fois les fichiers remplacés.
  final Future<void> Function() onRestored;
  final DateTime Function() clock;

  /// Fichiers du service de relevé ; sans eux, pas d'archive automatique.
  final BackgroundFiles? background;

  @override
  State<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends State<BackupScreen> {
  var _refresh = 0;
  var _busy = false;
  late final Future<String?> _latest = widget.files.latestArchive();

  BackupFiles get files => widget.files;
  DateTime Function() get clock => widget.clock;

  Future<(DateTime?, List<String>)> _health() async =>
      (await files.lastBackup(), unreadableFiles(await files.collect()));

  void _say(BuildContext pContext, String pMessage) {
    final vMessenger = ScaffoldMessenger.of(pContext);
    vMessenger.hideCurrentSnackBar();
    vMessenger.showSnackBar(SnackBar(content: Text(pMessage)));
  }

  Future<void> _save(BuildContext pContext) async {
    final vTexts = AppLocalizations.of(pContext);
    final vNow = clock();
    final vText = backupJson(await files.collect(), vNow);
    final vName = 'home-sauvegarde-${DateFormat('yyyy-MM-dd').format(vNow)}.json';
    final vSaved = await widget.saveFile(vName, Uint8List.fromList(utf8.encode(vText)));
    if (vSaved) {
      await files.markBackup(vNow);
      if (mounted) {
        setState(() => _refresh++);
      }
    }
    if (vSaved && pContext.mounted) {
      _say(pContext, vTexts.backupSaved);
    }
  }

  /// Sauvegarde chiffrée par un mot de passe choisi ici, rangé nulle part.
  Future<void> _saveEncrypted(BuildContext pContext) async {
    final vTexts = AppLocalizations.of(pContext);
    final vPassword = await showDialog<String>(
      context: pContext,
      builder: (_) => const BackupPasswordDialog(confirm: true),
    );
    if (vPassword == null || !mounted) {
      return;
    }
    setState(() => _busy = true);
    final vNow = clock();
    final String vText;
    try {
      vText = await encryptBackup(backupJson(await files.collect(), vNow), vPassword);
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
    final vName = 'home-sauvegarde-${DateFormat('yyyy-MM-dd').format(vNow)}-chiffree.json';
    final vSaved = await widget.saveFile(vName, Uint8List.fromList(utf8.encode(vText)));
    if (vSaved) {
      await files.markBackup(vNow);
      if (mounted) {
        setState(() => _refresh++);
      }
    }
    if (vSaved && pContext.mounted) {
      _say(pContext, vTexts.backupSavedEncrypted);
    }
  }

  Future<void> _restore(BuildContext pContext) async {
    final vText = await widget.pickFile();
    if (vText == null || !pContext.mounted) {
      return;
    }
    await _restoreText(pContext, vText);
  }

  Future<void> _restoreText(BuildContext pContext, String pEnvelope) async {
    final vTexts = AppLocalizations.of(pContext);
    var vText = pEnvelope;
    if (isEncryptedArchive(pEnvelope)) {
      final vRecovery = await showDialog<String>(
        context: pContext,
        builder: (_) => const ArchiveRecoveryDialog(),
      );
      if (vRecovery == null || !mounted) {
        return;
      }
      setState(() => _busy = true);
      final String? vPlain;
      try {
        vPlain = await decryptArchive(pEnvelope, vRecovery);
      } finally {
        if (mounted) {
          setState(() => _busy = false);
        }
      }
      if (vPlain == null) {
        if (pContext.mounted) {
          _say(pContext, vTexts.archiveWrongKey);
        }

        return;
      }
      vText = vPlain;
    } else if (isEncryptedBackup(pEnvelope)) {
      final vPassword = await showDialog<String>(
        context: pContext,
        builder: (_) => const BackupPasswordDialog(confirm: false),
      );
      if (vPassword == null || !mounted) {
        return;
      }
      setState(() => _busy = true);
      final String? vPlain;
      try {
        vPlain = await decryptBackup(pEnvelope, vPassword);
      } finally {
        if (mounted) {
          setState(() => _busy = false);
        }
      }
      if (vPlain == null) {
        if (pContext.mounted) {
          _say(pContext, vTexts.backupWrongPassword);
        }

        return;
      }
      vText = vPlain;
    }
    if (!pContext.mounted) {
      return;
    }
    final vParsed = parseBackup(vText);
    final vBackup = vParsed.backup;
    if (vBackup == null) {
      _say(pContext, switch (vParsed.problem!) {
        BackupProblem.notJson => vTexts.backupNotJson,
        BackupProblem.notBackup => vTexts.backupNotBackup,
        BackupProblem.wrongVersion => vTexts.backupWrongVersion,
        BackupProblem.empty => vTexts.backupEmpty,
      });

      return;
    }
    final vDate = vBackup.createdAt == null
        ? vTexts.backupUnknownDate
        : DateFormat.yMMMd(Localizations.localeOf(pContext).toString()).format(vBackup.createdAt!);
    final vChosen = await showDialog<Set<String>>(
      context: pContext,
      builder: (_) => BackupChoiceDialog(
        names: vBackup.files.keys.toList()..sort(),
        body: vTexts.backupRestoreBody(vBackup.files.length, vDate),
      ),
    );
    if (vChosen == null) {
      return;
    }
    final vCount = await files.restore({
      for (final vEntry in vBackup.files.entries)
        if (vChosen.contains(vEntry.key)) vEntry.key: vEntry.value,
    });
    await widget.onRestored();
    if (mounted) {
      setState(() => _refresh++);
    }
    if (pContext.mounted) {
      _say(pContext, vTexts.backupRestored(vCount));
    }
  }

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);

    return Scaffold(
      appBar: AppBar(title: Text(vTexts.backupTitle)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (_busy) const LinearProgressIndicator(),
          ExpandableText(vTexts.backupHelp),
          const SizedBox(height: 16),
          FutureBuilder<(DateTime?, List<String>)>(
            key: ValueKey(_refresh),
            future: _health(),
            builder: (pContext, pSnapshot) => pSnapshot.hasData
                ? Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: BackupHealthSection(
                      last: pSnapshot.data!.$1,
                      now: clock(),
                      unreadable: pSnapshot.data!.$2,
                    ),
                  )
                : const SizedBox.shrink(),
          ),
          FilledButton.icon(
            onPressed: () => _save(pContext),
            icon: const Icon(Icons.save_alt),
            label: Text(vTexts.backupSave),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            key: const Key('save-encrypted'),
            onPressed: _busy ? null : () => _saveEncrypted(pContext),
            icon: const Icon(Icons.lock_outline),
            label: Text(vTexts.backupSaveEncrypted),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () => _restore(pContext),
            icon: const Icon(Icons.restore),
            label: Text(vTexts.backupRestore),
          ),
          FutureBuilder<String?>(
            future: _latest,
            builder: (pContext, pSnapshot) => pSnapshot.data == null
                ? const SizedBox.shrink()
                : Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: OutlinedButton.icon(
                      key: const Key('restore-latest'),
                      onPressed: () => _restoreText(pContext, pSnapshot.data!),
                      icon: const Icon(Icons.history),
                      label: Text(vTexts.backupRestoreLatest),
                    ),
                  ),
          ),
          const SizedBox(height: 16),
          Text(vTexts.backupSecrets, style: Theme.of(pContext).textTheme.bodySmall),
          if (widget.background != null) ...[
            const SizedBox(height: 16),
            AutoArchiveSection(files: widget.background!),
          ],
          const SizedBox(height: 24),
          DataSizeSection(files: files, refresh: _refresh),
          const SizedBox(height: 16),
          DataPurgeSection(
            files: files,
            clock: clock,
            onPurged: () async {
              await widget.onRestored();
              if (mounted) {
                setState(() => _refresh++);
              }
            },
          ),
        ],
      ),
    );
  }
}
