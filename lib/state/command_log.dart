import 'package:flutter/foundation.dart';

import '../logic/command_history.dart';
import '../storage/command_store.dart';

/// Historique des commandes envoyées. Écrire dedans ne doit jamais bloquer une commande : une
/// erreur de fichier est avalée. L'appli et le service d'arrière-plan écrivent dans le même
/// fichier : chaque ajout relit donc le fichier avant d'écrire, pour ne pas effacer l'autre.
class CommandLog extends ChangeNotifier {
  CommandLog(this._store, {DateTime Function()? clock}) : _clock = clock ?? DateTime.now;

  final CommandStore _store;
  final DateTime Function() _clock;
  var _history = <CommandEntry>[];

  List<CommandEntry> get history => List.unmodifiable(_history);

  Future<void> load() async {
    _history = await _store.load();
    notifyListeners();
  }

  /// Efface tout l'historique. Contrairement à un ajout, une erreur d'écriture se voit : on ne dit
  /// pas « effacé » si le fichier est resté plein.
  Future<void> clear() async {
    await _store.save(const []);
    _history = [];
    notifyListeners();
  }

  /// Note une commande qui a abouti.
  Future<void> add(
    CommandKind pKind,
    String pText, {
    CommandSource pSource = CommandSource.manual,
  }) async {
    try {
      _history = addCommand(
        await _store.load(),
        CommandEntry(at: _clock(), kind: pKind, text: pText, source: pSource),
      );
      await _store.save(_history);
      notifyListeners();
    } on Object {
      // Le journal ne doit jamais bloquer une commande
    }
  }
}
