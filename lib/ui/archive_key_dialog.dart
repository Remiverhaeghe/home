import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/archive_crypto.dart';
import 'action_label.dart';

/// Montre une seule fois la clé de récupération de l'archive chiffrée. Rend vrai quand
/// l'utilisateur confirme l'avoir notée : seulement alors le chiffrement est activé.
class ArchiveKeyDialog extends StatefulWidget {
  const ArchiveKeyDialog({super.key, required this.recovery});

  final String recovery;

  @override
  State<ArchiveKeyDialog> createState() => _ArchiveKeyDialogState();
}

class _ArchiveKeyDialogState extends State<ArchiveKeyDialog> {
  bool _noted = false;

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);

    return AlertDialog(
      title: Text(vTexts.archiveKeyTitle),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(vTexts.archiveKeyBody),
            const SizedBox(height: 12),
            SelectableText(
              recoveryKeyForReading(widget.recovery),
              key: const Key('archive-key-text'),
              style: const TextStyle(fontFamily: 'monospace', fontSize: 16),
            ),
            TextButton.icon(
              key: const Key('archive-key-copy'),
              onPressed: () => Clipboard.setData(ClipboardData(text: widget.recovery)),
              icon: const Icon(Icons.copy),
              label: Text(vTexts.archiveKeyCopy),
            ),
            CheckboxListTile(
              key: const Key('archive-key-noted'),
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              title: Text(vTexts.archiveKeyNoted),
              value: _noted,
              onChanged: (pValue) => setState(() => _noted = pValue ?? false),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(pContext, false),
          child: ActionLabel(Icons.close, vTexts.cancel),
        ),
        FilledButton(
          key: const Key('archive-key-confirm'),
          onPressed: _noted ? () => Navigator.pop(pContext, true) : null,
          child: ActionLabel(Icons.key, vTexts.archiveKeyEnable),
        ),
      ],
    );
  }
}
