import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../storage/note_photos.dart';
import 'action_label.dart';

/// Ce que renvoie la saisie d'une note : le texte et, au choix, le nom de la photo jointe.
class RoomNoteInput {
  const RoomNoteInput(this.text, this.photo);

  final String text;
  final String? photo;
}

/// Saisie d'une note sur une pièce ; renvoie le texte (et la photo), ou rien si on annule.
class RoomNoteDialog extends StatefulWidget {
  const RoomNoteDialog({super.key, this.photos});

  /// Photos jointes aux notes ; sans lui, le dialogue n'offre pas de photo.
  final NotePhotos? photos;

  @override
  State<RoomNoteDialog> createState() => _RoomNoteDialogState();
}

class _RoomNoteDialogState extends State<RoomNoteDialog> {
  final _text = TextEditingController();
  String? _photo;
  bool _saved = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _take() async {
    final vName = await widget.photos!.take();
    if (vName == null || !mounted) {
      return;
    }
    await _dropPhoto();
    setState(() => _photo = vName);
  }

  /// Efface la photo en cours : une photo prise puis abandonnée ne doit pas rester sur le téléphone.
  Future<void> _dropPhoto() async {
    final vOld = _photo;
    _photo = null;
    if (vOld != null) {
      await widget.photos!.delete(vOld);
    }
  }

  Future<void> _cancel(BuildContext pContext) async {
    await _dropPhoto();
    if (pContext.mounted) {
      Navigator.pop(pContext);
    }
  }

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vPhotos = widget.photos;

    return PopScope(
      onPopInvokedWithResult: (pDidPop, pResult) {
        if (pDidPop && !_saved) {
          _dropPhoto();
        }
      },
      child: AlertDialog(
        title: Text(vTexts.roomSheetNoteAdd),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                key: const Key('room-note-text'),
                controller: _text,
                autofocus: true,
                decoration: InputDecoration(labelText: vTexts.roomSheetNoteText),
              ),
              if (vPhotos != null) ...[
                const SizedBox(height: 12),
                if (_photo != null)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image(
                      key: const Key('room-note-preview'),
                      image: vPhotos.image(_photo!),
                      height: 120,
                      fit: BoxFit.cover,
                    ),
                  ),
                Wrap(
                  spacing: 8,
                  children: [
                    TextButton.icon(
                      key: const Key('room-note-photo'),
                      onPressed: _take,
                      icon: const Icon(Icons.photo_camera_outlined),
                      label: Text(vTexts.roomNotePhotoAdd),
                    ),
                    if (_photo != null)
                      TextButton(
                        key: const Key('room-note-photo-remove'),
                        onPressed: () async {
                          await _dropPhoto();
                          setState(() {});
                        },
                        child: ActionLabel(Icons.delete_outline, vTexts.roomNotePhotoRemove),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            key: const Key('room-note-cancel'),
            onPressed: () => _cancel(pContext),
            child: ActionLabel(Icons.close, vTexts.cancel),
          ),
          TextButton(
            key: const Key('room-note-save'),
            onPressed: () {
              if (_text.text.trim().isNotEmpty) {
                _saved = true;
                Navigator.pop(pContext, RoomNoteInput(_text.text.trim(), _photo));
              }
            },
            child: ActionLabel(Icons.check, vTexts.save),
          ),
        ],
      ),
    );
  }
}
