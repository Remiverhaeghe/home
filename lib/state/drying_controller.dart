import 'package:flutter/foundation.dart';

import '../storage/drying_store.dart';

/// Pièces dont le séchage est suivi, avec la date de début du suivi.
class DryingController extends ChangeNotifier {
  DryingController(this._store);

  final DryingStore _store;
  var _watched = <String, DateTime>{};

  /// Début du suivi de chaque pièce suivie, par nom de pièce.
  Map<String, DateTime> get watched => Map.unmodifiable(_watched);

  Future<void> load() async {
    _watched = await _store.load();
    notifyListeners();
  }

  /// Date de début du suivi de la pièce, null si elle n'est pas suivie.
  DateTime? since(String pRoom) => _watched[pRoom];

  Future<void> start(String pRoom, DateTime pNow) async {
    _watched = {..._watched, pRoom: pNow};
    await _store.save(_watched);
    notifyListeners();
  }

  Future<void> stop(String pRoom) async {
    _watched = {..._watched}..remove(pRoom);
    await _store.save(_watched);
    notifyListeners();
  }
}
