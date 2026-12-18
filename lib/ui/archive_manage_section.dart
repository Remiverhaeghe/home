import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/archive_crypto.dart';
import '../logic/archive_reminder.dart';
import '../logic/backup.dart';
import '../logic/data_tools.dart';
import '../storage/backup_files.dart';
import '../storage/background_files.dart';
import 'action_label.dart';
import 'archive_recovery_dialog.dart';

/// Gestion des archives automatiques : poids et tri, et, quand elles sont chiffrées, contrôle de la
/// clé de récupération (une clé jamais essayée peut être fausse) avec un rappel tous les trois mois.
class ArchiveManageSection extends StatefulWidget {
  const ArchiveManageSection({
    super.key,
    required this.files,
    required this.encrypted,
    this.clock = DateTime.now,
  });

  final BackgroundFiles files;
  final bool encrypted;
  final DateTime Function() clock;

  @override
  State<ArchiveManageSection> createState() => _ArchiveManageSectionState();
}

class _ArchiveManageSectionState extends State<ArchiveManageSection> {
  late final _backups = BackupFiles(widget.files.folder);
  late Future<({int count, int bytes})> _weight = _backups.archiveWeight();
  late Future<DateTime?> _checked = widget.files.archiveKeyChecked();
  String? _message;
  bool _busy = false;

  Future<void> _trim() async {
    final vTexts = AppLocalizations.of(context);
    final vRemoved = await _backups.trimArchives(2);
    if (!mounted) {
      return;
    }
    setState(() {
      _message = vTexts.archiveTrimmed(vRemoved);
      _weight = _backups.archiveWeight();
    });
  }

  /// Ouvre la dernière archive avec la clé saisie, sans rien restaurer.
  Future<void> _checkKey() async {
    final vTexts = AppLocalizations.of(context);
    final vLatest = await _backups.latestArchiveDated();
    if (!mounted) {
      return;
    }
    if (vLatest == null || !isEncryptedArchive(vLatest.text)) {
      setState(() => _message = vTexts.archiveCheckNone);

      return;
    }
    final vRecovery = await showDialog<String>(
      context: context,
      builder: (_) => const ArchiveRecoveryDialog(),
    );
    if (vRecovery == null || !mounted) {
      return;
    }
    setState(() => _busy = true);
    final vPlain = await decryptArchive(vLatest.text, vRecovery);
    final vOk = vPlain != null && parseBackup(vPlain).backup != null;
    final vNow = widget.clock();
    if (vOk) {
      await widget.files.markArchiveKeyChecked(vNow);
    }
    if (!mounted) {
      return;
    }
    final vDay = DateFormat.yMMMd(Localizations.localeOf(context).toString()).format(vLatest.day);
    setState(() {
      _busy = false;
      _message = vOk ? vTexts.archiveCheckOk(vDay) : vTexts.archiveWrongKey;
      // La date vient d'être écrite : inutile de la relire sur le disque, l'état suit au rendu suivant
      if (vOk) {
        _checked = Future<DateTime?>.value(vNow);
      }
    });
  }

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vSmall = Theme.of(pContext).textTheme.bodySmall;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FutureBuilder<({int count, int bytes})>(
          future: _weight,
          builder: (pContext, pSnapshot) {
            final vWeight = pSnapshot.data;
            if (vWeight == null || vWeight.count == 0) {
              return const SizedBox.shrink();
            }

            return Row(
              children: [
                Expanded(
                  child: Text(
                    vTexts.archiveWeight(vWeight.count, formatBytes(vWeight.bytes)),
                    key: const Key('archive-weight'),
                    style: vSmall,
                  ),
                ),
                if (vWeight.count > 2)
                  TextButton(
                    key: const Key('archive-trim'),
                    onPressed: _trim,
                    child: ActionLabel(Icons.content_cut, vTexts.archiveTrim),
                  ),
              ],
            );
          },
        ),
        if (widget.encrypted) ...[
          Text(vTexts.archiveKeyHelp, style: vSmall),
          FutureBuilder<DateTime?>(
            future: _checked,
            builder: (pContext, pSnapshot) {
              if (pSnapshot.connectionState != ConnectionState.done) {
                return const SizedBox.shrink();
              }
              final vDate = pSnapshot.data;
              final vDue = archiveKeyCheckDue(vDate, widget.clock());
              final vWhen = DateFormat.yMMMd(Localizations.localeOf(pContext).toString());

              return Text(
                vDate == null
                    ? vTexts.archiveCheckNever
                    : vDue
                    ? vTexts.archiveCheckDue
                    : vTexts.archiveCheckedOn(vWhen.format(vDate)),
                key: const Key('archive-check-state'),
                style: vDue
                    ? vSmall?.copyWith(color: Theme.of(pContext).colorScheme.error)
                    : vSmall,
              );
            },
          ),
          TextButton(
            key: const Key('archive-check-key'),
            onPressed: _busy ? null : _checkKey,
            child: ActionLabel(Icons.fact_check_outlined, vTexts.archiveCheckKey),
          ),
        ],
        if (_message != null) Text(_message!, key: const Key('archive-message')),
      ],
    );
  }
}
