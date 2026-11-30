import 'package:flutter/foundation.dart';

import '../logic/home_indicators.dart';
import '../logic/sensor_list.dart';
import '../storage/list_prefs_store.dart';

/// Affichage de la liste des capteurs : tri, filtre, regroupement et favoris.
class ListPrefsController extends ChangeNotifier {
  ListPrefsController(this._store);

  final ListPrefsStore _store;
  var _prefs = const ListPrefs();

  ListPrefs get prefs => _prefs;

  Future<void> load() async {
    _prefs = await _store.load();
    notifyListeners();
  }

  Future<void> _change(ListPrefs pPrefs) async {
    _prefs = pPrefs;
    await _store.save(_prefs);
    notifyListeners();
  }

  Future<void> setSort(ListSort pSort) => _change(_prefs.copyWith(sort: pSort));

  Future<void> setFilter(ListFilter pFilter) => _change(_prefs.copyWith(filter: pFilter));

  Future<void> setGrouped({required bool pGrouped}) => _change(_prefs.copyWith(grouped: pGrouped));

  /// Ajoute ou retire un capteur des favoris.
  Future<void> toggleFavorite(String pSensorName) {
    final vFavorites = {..._prefs.favorites};
    if (!vFavorites.add(pSensorName)) {
      vFavorites.remove(pSensorName);
    }

    return _change(_prefs.copyWith(favorites: vFavorites));
  }

  /// Ajoute ou retire un indicateur de l'accueil ; au-delà de [maxIndicators], l'ajout est refusé
  /// (false).
  Future<bool> toggleIndicator(HomeIndicator pKind) async {
    final vChosen = [..._prefs.indicators];
    if (!vChosen.remove(pKind)) {
      if (vChosen.length >= maxIndicators) {
        return false;
      }
      vChosen.add(pKind);
    }
    await _change(_prefs.copyWith(indicators: vChosen));

    return true;
  }

  /// Remet l'affichage de départ ; les favoris et les indicateurs sont gardés.
  Future<void> reset() =>
      _change(ListPrefs(favorites: _prefs.favorites, indicators: _prefs.indicators));
}
