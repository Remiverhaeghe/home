import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import 'action_label.dart';

/// Confirmation de la restauration, avec le choix des fichiers à reprendre (tous cochés au départ).
/// Renvoie les noms choisis, ou rien si on annule.
class BackupChoiceDialog extends StatefulWidget {
  const BackupChoiceDialog({super.key, required this.names, required this.body});

  final List<String> names;
  final String body;

  @override
  State<BackupChoiceDialog> createState() => _BackupChoiceDialogState();
}

class _BackupChoiceDialogState extends State<BackupChoiceDialog> {
  late final Set<String> _chosen = {...widget.names};

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);

    return AlertDialog(
      title: Text(vTexts.backupRestoreTitle),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.body),
            const SizedBox(height: 12),
            Text(vTexts.backupRestoreChoose, style: Theme.of(pContext).textTheme.titleSmall),
            for (final vName in widget.names)
              CheckboxListTile(
                key: Key('restore-file-$vName'),
                dense: true,
                contentPadding: EdgeInsets.zero,
                value: _chosen.contains(vName),
                title: Text(vName),
                onChanged: (pValue) => setState(() {
                  if (pValue ?? false) {
                    _chosen.add(vName);
                  } else {
                    _chosen.remove(vName);
                  }
                }),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(pContext),
          child: ActionLabel(Icons.close, vTexts.cancel),
        ),
        FilledButton(
          onPressed: _chosen.isEmpty ? null : () => Navigator.pop(pContext, _chosen),
          child: ActionLabel(Icons.check, vTexts.backupRestoreGo),
        ),
      ],
    );
  }
}
