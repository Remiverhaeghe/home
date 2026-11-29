/// Budget de chantier par pièce : des dépenses saisies à la main (matériaux, artisan), avec un
/// total par pièce. Rien n'est supposé : Home ne connaît aucun prix.
library;

import 'dart:convert';

/// Une dépense de chantier.
class BudgetItem {
  const BudgetItem({
    required this.at,
    required this.room,
    required this.label,
    required this.amount,
  });

  /// Jour de la dépense, à minuit.
  final DateTime at;
  final String room;
  final String label;

  /// Montant en euros, strictement positif.
  final double amount;

  Map<String, Object> toJson() => {
    'at': at.toIso8601String(),
    'room': room,
    'label': label,
    'amount': amount,
  };
}

/// Fichier `budget-chantier.json`, version 1.
String siteBudgetJson(List<BudgetItem> pItems) => jsonEncode({
  'version': 1,
  'items': [for (final vItem in pItems) vItem.toJson()],
});

/// Relit le fichier ; une ligne illisible ou à montant nul est ignorée, un fichier abîmé ou d'une
/// autre version donne une liste vide.
List<BudgetItem> parseSiteBudget(String pText) {
  final Object? vRoot;
  try {
    vRoot = jsonDecode(pText);
  } on FormatException {
    return [];
  }
  if (vRoot is! Map<String, dynamic> || vRoot['version'] != 1 || vRoot['items'] is! List) {
    return [];
  }
  final rItems = <BudgetItem>[];
  for (final vEntry in vRoot['items'] as List) {
    if (vEntry is! Map<String, dynamic>) {
      continue;
    }
    final vAt = vEntry['at'] is String ? DateTime.tryParse(vEntry['at'] as String) : null;
    final vRoom = vEntry['room'];
    final vLabel = vEntry['label'];
    final vAmount = vEntry['amount'];
    if (vAt != null &&
        vRoom is String &&
        vRoom.isNotEmpty &&
        vLabel is String &&
        vLabel.trim().isNotEmpty &&
        vAmount is num &&
        vAmount > 0) {
      rItems.add(
        BudgetItem(
          at: DateTime(vAt.year, vAt.month, vAt.day),
          room: vRoom,
          label: vLabel,
          amount: vAmount.toDouble(),
        ),
      );
    }
  }

  return rItems;
}

/// Dépenses d'une pièce, de la plus ancienne à la plus récente.
List<BudgetItem> itemsOfRoom(List<BudgetItem> pItems, String pRoom) => [
  for (final vItem in pItems)
    if (vItem.room == pRoom) vItem,
]..sort((pA, pB) => pA.at.compareTo(pB.at));

/// Total des dépenses d'une pièce.
double roomTotal(List<BudgetItem> pItems, String pRoom) =>
    itemsOfRoom(pItems, pRoom).fold<double>(0, (pSum, pItem) => pSum + pItem.amount);

/// Total par pièce, des pièces ayant au moins une dépense.
Map<String, double> totalsByRoom(List<BudgetItem> pItems) {
  final rTotals = <String, double>{};
  for (final vItem in pItems) {
    rTotals[vItem.room] = (rTotals[vItem.room] ?? 0) + vItem.amount;
  }

  return rTotals;
}
