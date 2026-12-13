import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import 'action_label.dart';

/// Demande la clé de récupération d'une archive chiffrée. Rend la clé saisie, null si annulé.
class ArchiveRecoveryDialog extends StatefulWidget {
  const ArchiveRecoveryDialog({super.key});

  @override
  State<ArchiveRecoveryDialog> createState() => _ArchiveRecoveryDialogState();
}

class _ArchiveRecoveryDialogState extends State<ArchiveRecoveryDialog> {
  final _key = TextEditingController();

  @override
  void dispose() {
    _key.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);

    return AlertDialog(
      title: Text(vTexts.archiveAskKeyTitle),
      content: TextField(
        key: const Key('archive-recovery-key'),
        controller: _key,
        autofocus: true,
        autocorrect: false,
        enableSuggestions: false,
        decoration: InputDecoration(labelText: vTexts.archiveKeyField),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(pContext),
          child: ActionLabel(Icons.close, vTexts.cancel),
        ),
        FilledButton(
          key: const Key('archive-recovery-ok'),
          onPressed: () {
            if (_key.text.trim().isNotEmpty) {
              Navigator.pop(pContext, _key.text);
            }
          },
          child: ActionLabel(Icons.check, vTexts.backupAskPasswordGo),
        ),
      ],
    );
  }
}
