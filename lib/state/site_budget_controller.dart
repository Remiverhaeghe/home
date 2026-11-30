import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../logic/chantier_exchange.dart';
import '../logic/chantier_shopping.dart';
import '../logic/site_budget.dart';
import '../storage/course_list_store.dart';
import '../storage/quote_files.dart';
import '../storage/site_budget_store.dart';

/// Dépenses de chantier par pièce et budget prévu.
class SiteBudgetController extends ChangeNotifier {
  SiteBudgetController(
    this._store, {
    DateTime Function() clock = DateTime.now,
    this.quotes,
    CourseListStore? courseStore,
  }) : _clock = clock,
       _courseStore = courseStore;

  final SiteBudgetStore _store;

  /// Liste de courses reçue d'Atelier ; sans lui, elle n'est pas gardée.
  final CourseListStore? _courseStore;
  var _courses = const <CourseLine>[];

  /// Devis et factures joints aux dépenses ; sans lui, pas de pièce jointe.
  final QuoteFiles? quotes;
  final DateTime Function() _clock;
  var _sequence = 0;
  var _data = const SiteBudgetData();

  List<BudgetItem> get items => List.unmodifiable(_data.items);
  SiteBudgetData get data => _data;

  /// Courses des pièces, telles qu'Atelier les a calculées.
  List<CourseLine> get courses => List.unmodifiable(_courses);

  Future<void> load() async {
    _courses = await _courseStore?.load() ?? const [];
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
    String? pQuote,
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
            quote: pQuote,
            id: 'home:${_clock().microsecondsSinceEpoch}-${_sequence++}',
          ),
        ],
        planned: _data.planned,
      ),
    );

    return true;
  }

  /// Retire une dépense et le devis qui lui était joint.
  Future<void> remove(BudgetItem pItem) async {
    final vQuote = pItem.quote;
    if (vQuote != null) {
      await quotes?.delete(vQuote);
    }
    await _set(
      SiteBudgetData(
        items: [
          for (final vItem in _data.items)
            if (!identical(vItem, pItem)) vItem,
        ],
        planned: _data.planned,
      ),
    );
  }

  /// Reprend les dépenses d'un fichier d'échange (Atelier ou un autre téléphone) : celles dont
  /// l'identifiant est déjà là sont ignorées. Renvoie le nombre de dépenses ajoutées, ou null quand
  /// le fichier n'est pas un échange de dépenses de chantier.
  Future<int?> importExchange(String pText) async {
    final vParsed = parseChantierExchange(pText);
    if (vParsed == null) {
      return null;
    }
    final vMerged = mergeChantier(_data, vParsed);
    if (vMerged.added > 0 || !identical(vMerged.data, _data)) {
      await _set(vMerged.data);
    }
    await _importCourses(pText);

    return vMerged.added;
  }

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

  /// Reprend la liste de courses d'un fichier d'Atelier ; sans clé `shopping`, rien ne change.
  Future<void> _importCourses(String pText) async {
    final vStore = _courseStore;
    final vRoot = jsonDecode(pText);
    final vIncoming = vRoot is Map<String, dynamic> ? parseExchangeShopping(vRoot) : null;
    if (vStore == null || vIncoming == null) {
      return;
    }
    _courses = mergeCourses(_courses, vIncoming);
    await vStore.save(_courses);
    notifyListeners();
  }

  /// Coche ou décoche une ligne de courses.
  Future<void> setCourseDone(String pId, bool pDone) async {
    final vStore = _courseStore;
    if (vStore == null) {
      return;
    }
    _courses = [for (final vLine in _courses) vLine.id == pId ? vLine.withDone(pDone) : vLine];
    await vStore.save(_courses);
    notifyListeners();
  }
}
