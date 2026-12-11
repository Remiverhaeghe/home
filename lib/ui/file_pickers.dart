import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';

/// Choix d'un fichier d'échange ; renvoie son texte, ou null si l'utilisateur renonce.
typedef TextFilePicker = Future<String?> Function();

Future<String?> pickTextFile() async {
  final vFile = await FilePicker.pickFile();
  final rText = vFile == null ? null : utf8.decode(await vFile.readAsBytes(), allowMalformed: true);

  return rText;
}

/// Fichiers choisis avec leur nom : celui d'un export ThermoPro donne le nom du capteur. La liste
/// est vide quand l'utilisateur renonce.
typedef NamedFilesPicker = Future<List<({String name, String text})>> Function();

Future<List<({String name, String text})>> pickNamedTextFiles() async {
  final vFiles = await FilePicker.pickFiles();

  return [
    for (final vFile in vFiles)
      (name: vFile.name, text: utf8.decode(await vFile.readAsBytes(), allowMalformed: true)),
  ];
}

/// Choix d'une image dans la galerie ; renvoie ses octets, ou null si l'utilisateur renonce.
typedef ImageBytesPicker = Future<Uint8List?> Function();

Future<Uint8List?> pickGalleryImage() async {
  final vFile = await ImagePicker().pickImage(source: ImageSource.gallery);

  return vFile?.readAsBytes();
}

/// Enregistrement d'un fichier choisi par l'utilisateur ; renvoie false s'il renonce.
typedef FileSaver = Future<bool> Function(String pFileName, Uint8List pBytes);

Future<bool> saveFileDialog(String pFileName, Uint8List pBytes) async {
  final vSaved = await FilePicker.saveFile(fileName: pFileName, bytes: pBytes);

  return vSaved != null;
}
