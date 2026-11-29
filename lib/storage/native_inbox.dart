import 'dart:io';

import '../logic/native_action.dart';

/// Boîte aux lettres des demandes venues de l'Android natif : le widget, la tuile et les raccourcis
/// écrivent une ligne dans `commandes_natives.jsonl` (voir `NativeCommands.kt`), Home la prend.
class NativeInbox {
  NativeInbox(Directory pFolder) : _file = File('${pFolder.path}/commandes_natives.jsonl');

  final File _file;

  /// Dépose une demande, comme le fait le code natif.
  Future<void> post(NativeAction pAction, DateTime pAt) => _file.writeAsString(
    '${nativeActionLine(pAction, pAt)}\n',
    mode: FileMode.append,
    flush: true,
  );

  /// Prend les demandes en attente et vide la boîte. Sans fichier, rien à prendre.
  Future<List<NativeAction>> take() async {
    if (!await _file.exists()) {
      return [];
    }
    final vTaken = File('${_file.path}.pris');
    try {
      // Renommer d'abord : une demande déposée pendant la lecture reste pour le tour suivant
      await _file.rename(vTaken.path);
    } on FileSystemException {
      return [];
    }
    final vText = await vTaken.readAsString();
    await vTaken.delete();

    return parseNativeActions(vText);
  }
}
