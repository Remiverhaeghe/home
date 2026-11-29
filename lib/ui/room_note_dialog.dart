import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';

/// Saisie d'une note sur une pièce ; renvoie le texte, ou rien si on annule.
class RoomNoteDialog extends StatefulWidget {
  const RoomNoteDialog({super.key});

  @override
  State<RoomNoteDialog> createState() => _RoomNoteDialogState();
}

class _RoomNoteDialogState extends State<RoomNoteDialog> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);

    return AlertDialog(
      title: Text(vTexts.roomSheetNoteAdd),
      content: TextField(
        key: const Key('room-note-text'),
        controller: _text,
        autofocus: true,
        decoration: InputDecoration(labelText: vTexts.roomSheetNoteText),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(pContext), child: Text(vTexts.cancel)),
        TextButton(
          key: const Key('room-note-save'),
          onPressed: () {
            if (_text.text.trim().isNotEmpty) {
              Navigator.pop(pContext, _text.text.trim());
            }
          },
          child: Text(vTexts.save),
        ),
      ],
    );
  }
}
