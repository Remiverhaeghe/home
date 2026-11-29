import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';

import '../storage/quote_files.dart';

/// Ouvre le sélecteur de fichiers du système pour joindre un devis ou une facture ; rend null si on
/// renonce. Aucune permission : c'est le sélecteur du système qui donne l'accès au fichier choisi.
Future<PickedQuote?> pickQuote() async {
  final vFile = await FilePicker.pickFile();
  if (vFile == null) {
    return null;
  }

  return (name: vFile.name, bytes: Uint8List.fromList(await vFile.readAsBytes()));
}
