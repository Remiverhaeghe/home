import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import 'action_label.dart';

/// Nom d'un lieu, à saisir ou à corriger. Null si on renonce.
Future<String?> showPlaceNameDialog(
  BuildContext pContext, {
  required String title,
  String initial = '',
}) => showDialog<String>(
  context: pContext,
  builder: (_) => _PlaceNameDialog(title: title, initial: initial),
);

class _PlaceNameDialog extends StatefulWidget {
  const _PlaceNameDialog({required this.title, required this.initial});

  final String title;
  final String initial;

  @override
  State<_PlaceNameDialog> createState() => _PlaceNameDialogState();
}

class _PlaceNameDialogState extends State<_PlaceNameDialog> {
  late final _name = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);

    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        key: const Key('place-name-field'),
        controller: _name,
        autofocus: true,
        decoration: InputDecoration(labelText: vTexts.placeListName),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(pContext),
          child: ActionLabel(Icons.close, vTexts.cancel),
        ),
        FilledButton(
          key: const Key('place-name-save'),
          onPressed: () => Navigator.pop(pContext, _name.text),
          child: ActionLabel(Icons.check, vTexts.save),
        ),
      ],
    );
  }
}
