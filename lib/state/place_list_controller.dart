import 'package:flutter/foundation.dart';

import '../logic/place_list.dart';
import '../storage/place_list_store.dart';

/// Liste des lieux : lecture, ajout, renommage, suppression et ordre.
class PlaceListController extends ChangeNotifier {
  PlaceListController(this._store);

  final PlaceListStore _store;
  var _list = const PlaceList();

  PlaceList get list => _list;

  Future<void> load() async {
    _list = await _store.load() ?? const PlaceList();
    notifyListeners();
  }

  Future<PlaceProblem?> _apply((PlaceList, PlaceProblem?) pResult) async {
    if (pResult.$2 != null) {
      return pResult.$2;
    }
    _list = pResult.$1;
    await _store.save(_list);
    notifyListeners();

    return null;
  }

  Future<PlaceProblem?> add(String pName) => _apply(_list.add(pName));

  Future<PlaceProblem?> rename(String pFrom, String pTo) => _apply(_list.rename(pFrom, pTo));

  /// Ajoute le lieu s'il manque (nom saisi à la main), sans erreur s'il existe déjà.
  Future<void> ensure(String pName) async {
    if (pName.trim().isNotEmpty && !_list.contains(pName)) {
      await add(pName);
    }
  }

  Future<void> remove(String pName) async {
    _list = _list.remove(pName);
    await _store.save(_list);
    notifyListeners();
  }

  Future<void> move(int pFrom, int pTo) async {
    _list = _list.move(pFrom, pTo);
    await _store.save(_list);
    notifyListeners();
  }
}
