import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/painting.dart';

import '../logic/notes.dart';
import '../logic/fire_and_log.dart';

/// Photos jointes aux notes de pièce : prises avec l'appareil photo, rangées sur le téléphone.
abstract class NotePhotos {
  /// Prend une photo ; renvoie son nom de fichier, ou null si on renonce ou si ça échoue.
  Future<String?> take();

  /// Image à afficher pour le nom de fichier donné.
  ImageProvider image(String pName);

  Future<void> delete(String pName);
}

/// Photos de test : les noms viennent d'une file, l'image est un pixel.
class MemoryNotePhotos implements NotePhotos {
  MemoryNotePhotos([List<String?> pNext = const []]) : next = [...pNext];

  final List<String?> next;
  final deleted = <String>[];

  @override
  Future<String?> take() async => next.isEmpty ? null : next.removeAt(0);

  @override
  ImageProvider image(String pName) => MemoryImage(
    Uint8List.fromList(const [
      0x89,
      0x50,
      0x4e,
      0x47,
      0x0d,
      0x0a,
      0x1a,
      0x0a,
      0x00,
      0x00,
      0x00,
      0x0d,
      0x49,
      0x48,
      0x44,
      0x52,
      0x00,
      0x00,
      0x00,
      0x01,
      0x00,
      0x00,
      0x00,
      0x01,
      0x08,
      0x06,
      0x00,
      0x00,
      0x00,
      0x1f,
      0x15,
      0xc4,
      0x89,
      0x00,
      0x00,
      0x00,
      0x0d,
      0x49,
      0x44,
      0x41,
      0x54,
      0x78,
      0x9c,
      0x63,
      0xf8,
      0xff,
      0xff,
      0x3f,
      0x00,
      0x05,
      0xfe,
      0x02,
      0xfe,
      0xdc,
      0xcc,
      0x59,
      0xe7,
      0x00,
      0x00,
      0x00,
      0x00,
      0x49,
      0x45,
      0x4e,
      0x44,
      0xae,
      0x42,
      0x60,
      0x82,
    ]),
  );

  @override
  Future<void> delete(String pName) async => deleted.add(pName);
}

/// Dossier `photos` de l'appli. [capture] ouvre l'appareil photo et rend le chemin du fichier pris ;
/// la photo est copiée ici sous un nom à nous, puis l'original temporaire est retiré.
class FileNotePhotos implements NotePhotos {
  FileNotePhotos(this.folder, this.capture, {DateTime Function() clock = DateTime.now})
    : _clock = clock;

  final Directory folder;
  final Future<String?> Function() capture;
  final DateTime Function() _clock;

  @override
  Future<String?> take() async {
    try {
      final vPath = await capture();
      if (vPath == null) {
        return null;
      }
      await folder.create(recursive: true);
      final vName = 'note-${_clock().microsecondsSinceEpoch}.jpg';
      final vSource = File(vPath);
      await vSource.copy('${folder.path}/$vName');
      try {
        await vSource.delete();
      } on FileSystemException {
        // Le cache de l'appareil photo se vide tout seul
      }

      return vName;
    } on Object catch (pError, pStack) {
      noteQuietFailure('photos des notes', pError, pStack);
      return null;
    }
  }

  @override
  ImageProvider image(String pName) => isPhotoName(pName)
      ? FileImage(File('${folder.path}/$pName'))
      : MemoryNotePhotos().image(pName);

  @override
  Future<void> delete(String pName) async {
    if (!isPhotoName(pName)) {
      return;
    }
    final vFile = File('${folder.path}/$pName');
    if (await vFile.exists()) {
      await vFile.delete();
    }
  }
}
