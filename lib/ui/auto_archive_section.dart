import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/archive_check.dart';
import '../logic/archive_crypto.dart';
import '../storage/background_files.dart';
import 'action_label.dart';
import 'archive_key_dialog.dart';
import 'archive_manage_section.dart';

/// Interrupteur de l'archive automatique : chaque semaine, le service de relevé range une copie
/// datée de la configuration et des relevés dans le dossier de l'appli (les quatre dernières).
class AutoArchiveSection extends StatefulWidget {
  const AutoArchiveSection({super.key, required this.files});

  final BackgroundFiles files;

  @override
  State<AutoArchiveSection> createState() => _AutoArchiveSectionState();
}

class _AutoArchiveSectionState extends State<AutoArchiveSection> {
  late Future<bool> _on = widget.files.archiveEnabled();
  late Future<String?> _key = widget.files.archiveKey();
  late final Future<ArchiveReport?> _report = widget.files.archiveReport();

  /// Crée la clé de récupération, la montre une seule fois et ne range la clé publique qu'une fois
  /// la clé notée.
  Future<void> _enableEncryption() async {
    final vKeys = await newArchiveKeys();
    if (!mounted) {
      return;
    }
    final vNoted = await showDialog<bool>(
      context: context,
      builder: (_) => ArchiveKeyDialog(recovery: vKeys.recovery),
    );
    if (vNoted != true) {
      return;
    }
    await widget.files.saveArchiveKey(vKeys.publicKey);
    if (mounted) {
      setState(() {
        _key = widget.files.archiveKey();
      });
    }
  }

  Future<void> _disableEncryption() async {
    await widget.files.removeArchiveKey();
    if (mounted) {
      setState(() {
        _key = widget.files.archiveKey();
      });
    }
  }

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FutureBuilder<bool>(
          future: _on,
          builder: (pContext, pSnapshot) => SwitchListTile(
            key: const Key('archive-switch'),
            contentPadding: EdgeInsets.zero,
            title: Text(vTexts.archiveTitle),
            subtitle: Text(vTexts.archiveHint),
            value: pSnapshot.data ?? false,
            onChanged: (pOn) async {
              await widget.files.setArchiveEnabled(pOn: pOn);
              if (mounted) {
                setState(() {
                  _on = widget.files.archiveEnabled();
                });
              }
            },
          ),
        ),
        FutureBuilder<String?>(
          future: _key,
          builder: (pContext, pSnapshot) {
            final vEncrypted = pSnapshot.data != null;

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  vEncrypted ? vTexts.archiveEncryptedOn : vTexts.archiveEncryptedOff,
                  key: const Key('archive-encryption-state'),
                  style: Theme.of(pContext).textTheme.bodySmall,
                ),
                TextButton(
                  key: const Key('archive-encryption-toggle'),
                  onPressed: vEncrypted ? _disableEncryption : _enableEncryption,
                  child: Text(vEncrypted ? vTexts.archiveEncryptOff : vTexts.archiveEncryptOn),
                ),
                if (vEncrypted) ...[
                  TextButton(
                    key: const Key('archive-change-key'),
                    onPressed: _enableEncryption,
                    child: ActionLabel(Icons.key, vTexts.archiveChangeKey),
                  ),
                  Text(vTexts.archiveKeepOldKey, style: Theme.of(pContext).textTheme.bodySmall),
                ],
                ArchiveManageSection(files: widget.files, encrypted: vEncrypted),
              ],
            );
          },
        ),
        FutureBuilder<ArchiveReport?>(
          future: _report,
          builder: (pContext, pSnapshot) {
            final vReport = pSnapshot.data;
            if (vReport == null) {
              return const SizedBox.shrink();
            }
            final vWhen = DateFormat.yMMMd(Localizations.localeOf(pContext).toString());

            return Text(
              vReport.ok
                  ? vTexts.archiveVerifiedOk(vReport.files, vWhen.format(vReport.at))
                  : vTexts.archiveVerifiedBad(vReport.problems.join(', ')),
              key: const Key('archive-report'),
              style: TextStyle(color: vReport.ok ? null : Theme.of(pContext).colorScheme.error),
            );
          },
        ),
      ],
    );
  }
}
