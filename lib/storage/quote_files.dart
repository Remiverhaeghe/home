import 'dart:io';
import 'dart:typed_data';

import '../logic/site_budget.dart';
import '../logic/fire_and_log.dart';

/// Taille maximale d'un devis joint : un PDF ou une photo, pas un dossier scanné.
const maxQuoteBytes = 10 * 1024 * 1024;

/// Fichier choisi par l'utilisateur : son nom d'origine et son contenu.
typedef PickedQuote = ({String name, Uint8List bytes});

/// Devis et factures joints aux dépenses : rangés sur le téléphone, sortis à la demande.
abstract class QuoteFiles {
  /// Choisit un fichier et le range ; renvoie le nom sous lequel il est gardé, ou null si on renonce,
  /// si le type n'est pas accepté (PDF, JPG, PNG) ou si le fichier est trop gros.
  Future<String?> attach();

  /// Propose d'enregistrer une copie du devis ; renvoie false si l'utilisateur renonce ou si le
  /// fichier manque.
  Future<bool> export(String pName);

  Future<void> delete(String pName);
}

/// Devis de test : les noms viennent d'une file, les exports et suppressions sont notés.
class MemoryQuoteFiles implements QuoteFiles {
  MemoryQuoteFiles([List<String?> pNext = const []]) : next = [...pNext];

  final List<String?> next;
  final exported = <String>[];
  final deleted = <String>[];

  @override
  Future<String?> attach() async => next.isEmpty ? null : next.removeAt(0);

  @override
  Future<bool> export(String pName) async {
    exported.add(pName);

    return true;
  }

  @override
  Future<void> delete(String pName) async => deleted.add(pName);
}

/// Dossier `devis` de l'appli. [pick] ouvre le sélecteur de fichiers, [save] propose
/// l'enregistrement d'une copie.
class FileQuoteFiles implements QuoteFiles {
  FileQuoteFiles(this.folder, this.pick, this.save, {DateTime Function() clock = DateTime.now})
    : _clock = clock;

  final Directory folder;
  final Future<PickedQuote?> Function() pick;
  final Future<bool> Function(String pFileName, Uint8List pBytes) save;
  final DateTime Function() _clock;

  /// Extension rangée : `jpeg` devient `jpg`, tout le reste hors PDF, JPG et PNG est refusé.
  static String? _extension(String pName) {
    final vDot = pName.lastIndexOf('.');
    if (vDot < 0) {
      return null;
    }
    final vExtension = pName.substring(vDot + 1).toLowerCase();

    return switch (vExtension) {
      'pdf' => 'pdf',
      'jpg' || 'jpeg' => 'jpg',
      'png' => 'png',
      _ => null,
    };
  }

  @override
  Future<String?> attach() async {
    try {
      final vPicked = await pick();
      if (vPicked == null) {
        return null;
      }
      final vExtension = _extension(vPicked.name);
      if (vExtension == null || vPicked.bytes.length > maxQuoteBytes) {
        return null;
      }
      await folder.create(recursive: true);
      final vName = 'devis-${_clock().microsecondsSinceEpoch}.$vExtension';
      await File('${folder.path}/$vName').writeAsBytes(vPicked.bytes, flush: true);

      return vName;
    } on Object catch (pError, pStack) {
      noteQuietFailure('devis joints', pError, pStack);
      return null;
    }
  }

  @override
  Future<bool> export(String pName) async {
    if (!isQuoteName(pName)) {
      return false;
    }
    final vFile = File('${folder.path}/$pName');
    if (!await vFile.exists()) {
      return false;
    }

    return save(pName, await vFile.readAsBytes());
  }

  @override
  Future<void> delete(String pName) async {
    if (!isQuoteName(pName)) {
      return;
    }
    final vFile = File('${folder.path}/$pName');
    if (await vFile.exists()) {
      await vFile.delete();
    }
  }
}
