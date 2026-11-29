import 'package:flutter/foundation.dart';

import '../logic/site_budget.dart';
import '../storage/site_budget_store.dart';

/// Dépenses de chantier par pièce et budget prévu.
class SiteBudgetController extends ChangeNotifier {
  SiteBudgetController(this._store);

  final SiteBudgetStore _store;
  var _data = const SiteBudgetData();

  List<BudgetItem> get items => List.unmodifiable(_data.items);
  SiteBudgetData get data => _data;

  Future<void> load() async {
    _data = await _store.load();
    notifyListeners();
  }

  Future<void> _set(SiteBudgetData pData) async {
    _data = pData;
    await _store.save(_data);
    notifyListeners();
  }

  /// Ajoute une dépense ; un libellé vide ou un montant qui n'est pas strictement positif est
  /// refusé (renvoie false).
  Future<bool> add(
    DateTime pDay,
    String pRoom,
    String pLabel,
    double pAmount, {
    ExpenseKind pKind = ExpenseKind.other,
  }) async {
    if (pLabel.trim().isEmpty || !(pAmount > 0) || !pAmount.isFinite) {
      return false;
    }
    await _set(
      SiteBudgetData(
        items: [
          ..._data.items,
          BudgetItem(
            at: DateTime(pDay.year, pDay.month, pDay.day),
            room: pRoom,
            label: pLabel.trim(),
            amount: pAmount,
            kind: pKind,
          ),
        ],
        planned: _data.planned,
      ),
    );

    return true;
  }

  Future<void> remove(BudgetItem pItem) => _set(
    SiteBudgetData(
      items: [
        for (final vItem in _data.items)
          if (!identical(vItem, pItem)) vItem,
      ],
      planned: _data.planned,
    ),
  );

  /// Fixe le budget prévu d'une pièce ; un montant nul ou négatif le retire. Renvoie false pour
  /// un montant qui n'est pas un nombre.
  Future<bool> setPlanned(String pRoom, double pAmount) async {
    if (pAmount.isNaN || pAmount.isInfinite) {
      return false;
    }
    final vPlanned = {..._data.planned};
    if (pAmount > 0) {
      vPlanned[pRoom] = pAmount;
    } else {
      vPlanned.remove(pRoom);
    }
    await _set(SiteBudgetData(items: _data.items, planned: vPlanned));

    return true;
  }
}
