import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import 'action_label.dart';

/// Choix des pièces à chauffer avant le réveil : une case par pièce, l'adresse de sa clim en clé.
/// Renvoie les adresses cochées, ou null si l'utilisateur renonce.
Future<Set<String>?> showWakeDialog(
  BuildContext pContext,
  Map<String, String> pRooms, {
  String? pTitle,
  String? pHint,
}) => showDialog<Set<String>>(
  context: pContext,
  builder: (_) => _WakeDialog(rooms: pRooms, title: pTitle, hint: pHint),
);

class _WakeDialog extends StatefulWidget {
  const _WakeDialog({required this.rooms, this.title, this.hint});

  final Map<String, String> rooms;
  final String? title;
  final String? hint;

  @override
  State<_WakeDialog> createState() => _WakeDialogState();
}

class _WakeDialogState extends State<_WakeDialog> {
  final _chosen = <String>{};

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);

    return AlertDialog(
      title: Text(widget.title ?? vTexts.planScenarioWakeTitle),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.hint ?? vTexts.wakeDialogHint),
            for (final vEntry in widget.rooms.entries)
              CheckboxListTile(
                key: Key('wake-${vEntry.key}'),
                contentPadding: EdgeInsets.zero,
                title: Text(vEntry.value),
                value: _chosen.contains(vEntry.key),
                onChanged: (pOn) => setState(
                  () => pOn == true ? _chosen.add(vEntry.key) : _chosen.remove(vEntry.key),
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(pContext),
          child: ActionLabel(Icons.close, vTexts.scheduleCancel),
        ),
        FilledButton(
          key: const Key('wake-confirm'),
          onPressed: _chosen.isEmpty ? null : () => Navigator.pop(pContext, {..._chosen}),
          child: ActionLabel(Icons.check, vTexts.scheduleSave),
        ),
      ],
    );
  }
}
