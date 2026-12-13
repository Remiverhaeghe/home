import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/airing.dart';
import 'action_label.dart';

/// Durée avant le rappel et Velux à ouvrir pour le scénario Aération. Renvoie les réglages
/// choisis, null si l'utilisateur renonce.
Future<AiringSettings?> showAiringSettingsDialog(
  BuildContext pContext, {
  required AiringSettings pCurrent,
  required List<String> pVeluxNames,
}) => showDialog<AiringSettings>(
  context: pContext,
  builder: (_) => _AiringSettingsDialog(current: pCurrent, veluxNames: pVeluxNames),
);

class _AiringSettingsDialog extends StatefulWidget {
  const _AiringSettingsDialog({required this.current, required this.veluxNames});

  final AiringSettings current;
  final List<String> veluxNames;

  @override
  State<_AiringSettingsDialog> createState() => _AiringSettingsDialogState();
}

class _AiringSettingsDialogState extends State<_AiringSettingsDialog> {
  late int _minutes = widget.current.minutes;
  late Set<String> _chosen = {
    for (final vName in widget.veluxNames)
      if (widget.current.opens(vName)) vName,
  };

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);

    return AlertDialog(
      title: Text(vTexts.airingSettingsTitle),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text(vTexts.airingSettingsDuration)),
                DropdownButton<int>(
                  key: const Key('airing-minutes'),
                  value: _minutes,
                  items: [
                    for (final vChoice in airingChoices)
                      DropdownMenuItem(
                        value: vChoice,
                        child: Text(vTexts.airingMinutesValue(vChoice)),
                      ),
                  ],
                  onChanged: (pChoice) => setState(() => _minutes = pChoice ?? _minutes),
                ),
              ],
            ),
            Text(vTexts.airingSettingsVelux),
            for (final vName in widget.veluxNames)
              CheckboxListTile(
                key: Key('airing-velux-$vName'),
                contentPadding: EdgeInsets.zero,
                title: Text(vName),
                value: _chosen.contains(vName),
                onChanged: (pOn) => setState(() {
                  if (pOn ?? false) {
                    _chosen = {..._chosen, vName};
                  } else {
                    _chosen = {..._chosen}..remove(vName);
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
        TextButton(
          key: const Key('airing-save'),
          // Tous cochés revient à « tous les Velux », y compris ceux ajoutés plus tard
          onPressed: _chosen.isEmpty
              ? null
              : () => Navigator.pop(
                  pContext,
                  AiringSettings(
                    minutes: _minutes,
                    velux: _chosen.length == widget.veluxNames.length ? null : _chosen,
                  ),
                ),
          child: ActionLabel(Icons.check, vTexts.save),
        ),
      ],
    );
  }
}
