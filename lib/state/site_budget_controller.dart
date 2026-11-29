import 'package:flutter/foundation.dart';

import '../logic/site_budget.dart';
import '../storage/site_budget_store.dart';

/// Dépenses de chantier par pièce.
class SiteBudgetController extends ChangeNotifier {
  SiteBudgetController(this._store);

  final SiteBudgetStore _store;
  var _items = <BudgetItem>[];

  List<BudgetItem> get items => List.unmodifiable(_items);

  Future<void> load() async {
    _items = await _store.load();
    notifyListeners();
  }

  /// Ajoute une dépense ; un libellé vide ou un montant qui n'est pas strictement positif est
  /// refusé (renvoie false).
  Future<bool> add(DateTime pDay, String pRoom, String pLabel, double pAmount) async {
    if (pLabel.trim().isEmpty || !(pAmount > 0) || pAmount.isInfinite) {
      return false;
    }
    _items = [
      ..._items,
      BudgetItem(
        at: DateTime(pDay.year, pDay.month, pDay.day),
        room: pRoom,
        label: pLabel.trim(),
        amount: pAmount,
      ),
    ];
    await _store.save(_items);
    notifyListeners();

    return true;
  }

  Future<void> remove(BudgetItem pItem) async {
    _items = [
      for (final vItem in _items)
        if (!identical(vItem, pItem)) vItem,
    ];
    await _store.save(_items);
    notifyListeners();
  }
}
