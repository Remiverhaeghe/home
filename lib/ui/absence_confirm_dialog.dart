import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/absence_check.dart';
import 'action_label.dart';

/// Rappelle ce que l'absence va changer et demande confirmation ; renvoie vrai si elle est lancée.
Future<bool> confirmAbsence(BuildContext pContext, List<AbsenceWarning> pWarnings) async {
  final vTexts = AppLocalizations.of(pContext);
  final vConfirmed = await showDialog<bool>(
    context: pContext,
    builder: (pDialog) => AlertDialog(
      title: Text(vTexts.absenceConfirmTitle),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final vWarning in pWarnings)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(vTexts.absenceWarning(vWarning.name)),
            ),
        ],
      ),
      actions: [
        TextButton(
          key: const Key('absence-cancel'),
          onPressed: () => Navigator.pop(pDialog, false),
          child: ActionLabel(Icons.close, vTexts.cancel),
        ),
        FilledButton(
          key: const Key('absence-confirm'),
          onPressed: () => Navigator.pop(pDialog, true),
          child: ActionLabel(Icons.check, vTexts.absenceConfirmStart),
        ),
      ],
    ),
  );

  return vConfirmed ?? false;
}
