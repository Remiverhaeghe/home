import 'package:flutter/foundation.dart';

import '../logic/window_rules.dart';
import '../storage/window_rules_store.dart';

/// Seuils de détection d'une fenêtre ouverte ; chaque changement devient aussi les seuils en
/// vigueur pour les alertes et la liste des fenêtres.
class WindowRulesController extends ChangeNotifier {
  WindowRulesController(this._store);

  final WindowRulesStore _store;
  var _rules = const WindowRules();

  WindowRules get rules => _rules;

  Future<void> load() async {
    _rules = await _store.load();
    activeWindowRules = _rules;
    notifyListeners();
  }

  Future<void> _change(WindowRules pRules) async {
    _rules = pRules;
    activeWindowRules = pRules;
    await _store.save(pRules);
    notifyListeners();
  }

  Future<void> setDrop(double pDegrees) => _change(_rules.copyWith(dropDegrees: pDegrees));

  Future<void> setWithin(int pMinutes) => _change(_rules.copyWith(withinMinutes: pMinutes));

  Future<void> setMin(int pMinutes) => _change(_rules.copyWith(minMinutes: pMinutes));

  Future<void> reset() => _change(const WindowRules());
}
