import 'package:flutter/foundation.dart';

import '../logic/dashboard_prefs.dart';
import '../storage/dashboard_prefs_store.dart';

/// Choix des blocs de l'accueil : lesquels, et dans quel ordre.
class DashboardPrefsController extends ChangeNotifier {
  DashboardPrefsController(this._store);

  final DashboardPrefsStore _store;
  var _prefs = const DashboardPrefs();

  DashboardPrefs get prefs => _prefs;

  Future<void> load() async {
    _prefs = await _store.load();
    notifyListeners();
  }

  Future<void> _change(List<DashBlock> pShown) async {
    _prefs = _prefs.copyWith(shown: pShown);
    await _store.save(_prefs);
    notifyListeners();
  }

  /// Montre ou cache un bloc ; un bloc montré à nouveau vient en dernier.
  Future<void> setShown(DashBlock pBlock, {required bool pShown}) {
    final vShown = [..._prefs.shown]..remove(pBlock);
    if (pShown) {
      vShown.add(pBlock);
    }

    return _change(vShown);
  }

  /// Déplace un bloc montré d'un cran vers le haut (-1) ou vers le bas (1).
  Future<void> move(DashBlock pBlock, int pStep) {
    final vShown = [..._prefs.shown];
    final vAt = vShown.indexOf(pBlock);
    final vTo = vAt + pStep;
    if (vAt < 0 || vTo < 0 || vTo >= vShown.length) {
      return Future.value();
    }
    vShown
      ..removeAt(vAt)
      ..insert(vTo, pBlock);

    return _change(vShown);
  }

  /// Dit si la pièce ou l'appareil de clé [pKey] est épinglé sur l'accueil.
  bool isFavorite(String pKey) => _prefs.favorites.contains(pKey);

  /// Épingle ou retire un favori. Le premier favori fait apparaître le bloc sur un accueil qui ne
  /// le montrait pas, juste après le bandeau d'état.
  Future<void> toggleFavorite(String pKey) async {
    final vFavorites = [..._prefs.favorites];
    final vShown = [..._prefs.shown];
    if (!vFavorites.remove(pKey)) {
      vFavorites.add(pKey);
      if (!vShown.contains(DashBlock.favorites)) {
        vShown.insert(vShown.indexOf(DashBlock.status) + 1, DashBlock.favorites);
      }
    }
    _prefs = _prefs.copyWith(shown: vShown, favorites: vFavorites);
    await _store.save(_prefs);
    notifyListeners();
  }

  Future<void> reset() => _change(defaultDashBlocks);

  /// Choisit l'onglet ouvert au lancement.
  Future<void> setStart(StartScreen pStart) async {
    _prefs = _prefs.copyWith(start: pStart);
    await _store.save(_prefs);
    notifyListeners();
  }
}
