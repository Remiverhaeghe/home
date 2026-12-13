import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import 'action_label.dart';

/// Demande confirmation avant d'effacer l'historique des commandes. Renvoie true si l'utilisateur
/// confirme.
Future<bool> confirmCommandClear(BuildContext pContext) async {
  final vTexts = AppLocalizations.of(pContext);
  final vAnswer = await showDialog<bool>(
    context: pContext,
    builder: (pDialog) => AlertDialog(
      title: Text(vTexts.commandsClearTitle),
      content: Text(vTexts.commandsClearBody),
      actions: [
        TextButton(
          key: const Key('commands-clear-cancel'),
          onPressed: () => Navigator.pop(pDialog, false),
          child: ActionLabel(Icons.close, vTexts.cancel),
        ),
        FilledButton(
          key: const Key('commands-clear-confirm'),
          onPressed: () => Navigator.pop(pDialog, true),
          child: ActionLabel(Icons.delete_outline, vTexts.commandsClearConfirm),
        ),
      ],
    ),
  );

  return vAnswer ?? false;
}
