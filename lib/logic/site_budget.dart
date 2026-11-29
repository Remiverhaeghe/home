/// Budget de chantier par pièce : des dépenses saisies à la main (matériaux, artisan), un budget
/// prévu par pièce et les totaux. Rien n'est supposé : Home ne connaît aucun prix.
library;

import 'dart:convert';

/// Nature d'une dépense ; `other` quand on ne précise pas.
enum ExpenseKind { materials, labour, other }

/// Une dépense de chantier.
class BudgetItem {
  BudgetItem({
    required this.at,
    required this.room,
    required this.label,
    required this.amount,
    this.kind = ExpenseKind.other,
    String? id,
    this.quote,
  }) : id = id ?? legacyBudgetId(at, room, label, amount, kind);

  /// Identifiant stable, pour l'échange avec Atelier : `home:` pour une dépense saisie ici,
  /// `atelier:` pour une dépense reçue d'Atelier.
  final String id;

  /// Jour de la dépense, à minuit.
  final DateTime at;
  final String room;
  final String label;

  /// Montant en euros, strictement positif.
  final double amount;
  final ExpenseKind kind;

  /// Nom du fichier du devis ou de la facture joint, rangé dans le dossier des devis du téléphone ;
  /// null sans pièce jointe. Il ne part pas dans l'échange avec Atelier.
  final String? quote;

  Map<String, Object> toJson() => {
    'id': id,
    'at': at.toIso8601String(),
    'room': room,
    'label': label,
    'amount': amount,
    'kind': kind.name,
    if (quote != null) 'quote': quote!,
  };
}

/// Nom de fichier de devis accepté : lettres, chiffres, tiret et souligné, une extension de document
/// ou d'image, sans dossier ; un nom venu d'un fichier abîmé ne doit jamais sortir du dossier.
bool isQuoteName(String pName) => RegExp(r'^[A-Za-z0-9_-]+\.(pdf|jpg|png)$').hasMatch(pName);

/// Identifiant d'une dépense d'un fichier qui n'en avait pas : le même contenu donne toujours le
/// même identifiant, pour que l'échange avec Atelier ne la double pas.
String legacyBudgetId(
  DateTime pAt,
  String pRoom,
  String pLabel,
  double pAmount,
  ExpenseKind pKind,
) {
  var vHash = 0x811c9dc5;
  for (final vUnit in '${pAt.toIso8601String()}|$pRoom|$pLabel|$pAmount|${pKind.name}'.codeUnits) {
    vHash = ((vHash ^ vUnit) * 0x01000193) & 0xffffffff;
  }

  return 'home:old-${vHash.toRadixString(16)}';
}

/// Contenu de `budget-chantier.json` : les dépenses et le budget prévu par pièce.
class SiteBudgetData {
  const SiteBudgetData({this.items = const [], this.planned = const {}});

  final List<BudgetItem> items;

  /// Budget prévu par pièce, en euros.
  final Map<String, double> planned;
}

/// Fichier `budget-chantier.json`, version 1 ; `kind` et `planned` s'ajoutent au format d'origine
/// sans le casser.
String siteBudgetJson(SiteBudgetData pData) => jsonEncode({
  'version': 1,
  'items': [for (final vItem in pData.items) vItem.toJson()],
  'planned': pData.planned,
});

/// Relit le fichier ; une ligne illisible ou à montant nul est ignorée, un fichier abîmé ou d'une
/// autre version est vide. Une nature inconnue ou absente devient `other`.
SiteBudgetData parseSiteBudget(String pText) {
  final Object? vRoot;
  try {
    vRoot = jsonDecode(pText);
  } on FormatException {
    return const SiteBudgetData();
  }
  if (vRoot is! Map<String, dynamic> || vRoot['version'] != 1 || vRoot['items'] is! List) {
    return const SiteBudgetData();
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
        vAmount > 0 &&
        vAmount.isFinite) {
      rItems.add(
        BudgetItem(
          at: DateTime(vAt.year, vAt.month, vAt.day),
          room: vRoom,
          label: vLabel,
          amount: vAmount.toDouble(),
          kind: ExpenseKind.values.firstWhere(
            (pKind) => pKind.name == vEntry['kind'],
            orElse: () => ExpenseKind.other,
          ),
          id: vEntry['id'] is String && (vEntry['id'] as String).isNotEmpty
              ? vEntry['id'] as String
              : null,
          quote: vEntry['quote'] is String && isQuoteName(vEntry['quote'] as String)
              ? vEntry['quote'] as String
              : null,
        ),
      );
    }
  }
  final rPlanned = <String, double>{};
  final vPlanned = vRoot['planned'];
  if (vPlanned is Map) {
    for (final vEntry in vPlanned.entries) {
      final vValue = vEntry.value;
      if (vEntry.key is String && vValue is num && vValue > 0 && vValue.isFinite) {
        rPlanned[vEntry.key as String] = vValue.toDouble();
      }
    }
  }

  return SiteBudgetData(items: rItems, planned: rPlanned);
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

/// Total par nature de dépense, pour les natures qui en ont.
Map<ExpenseKind, double> totalsByKind(List<BudgetItem> pItems) {
  final rTotals = <ExpenseKind, double>{};
  for (final vItem in pItems) {
    rTotals[vItem.kind] = (rTotals[vItem.kind] ?? 0) + vItem.amount;
  }

  return rTotals;
}

/// Reste du budget prévu d'une pièce : positif tant qu'il reste de la marge, négatif au-delà.
/// Null quand aucun budget n'est prévu pour la pièce.
double? remaining(SiteBudgetData pData, String pRoom) {
  final vPlanned = pData.planned[pRoom];

  return vPlanned == null ? null : vPlanned - roomTotal(pData.items, pRoom);
}

/// Budget de toute la maison : dépensé, prévu (somme des budgets prévus des pièces) et nombre de
/// pièces concernées.
class HouseBudget {
  const HouseBudget({required this.spent, required this.planned, required this.rooms});

  final double spent;
  final double planned;
  final int rooms;

  /// Reste du budget prévu, négatif au-delà ; null quand aucun budget n'est prévu.
  double? get remaining => planned > 0 ? planned - spent : null;
}

/// Totaux de la maison. Null quand il n'y a ni dépense ni budget prévu.
HouseBudget? houseBudget(SiteBudgetData pData) {
  final vRooms = {...pData.items.map((pItem) => pItem.room), ...pData.planned.keys};
  if (vRooms.isEmpty) {
    return null;
  }

  return HouseBudget(
    spent: pData.items.fold<double>(0, (pSum, pItem) => pSum + pItem.amount),
    planned: pData.planned.values.fold<double>(0, (pSum, pValue) => pSum + pValue),
    rooms: vRooms.length,
  );
}

/// Dépenses faites dans le mois de [pMonth].
List<BudgetItem> itemsOfMonth(List<BudgetItem> pItems, DateTime pMonth) => [
  for (final vItem in pItems)
    if (vItem.at.year == pMonth.year && vItem.at.month == pMonth.month) vItem,
];

String _two(int pValue) => pValue.toString().padLeft(2, '0');

/// Les dépenses en CSV (séparateur point-virgule, virgule décimale pour un tableur français) :
/// date, pièce, nature, objet, montant. Les points-virgules et retours à la ligne du texte sont
/// remplacés pour ne pas casser les colonnes.
String siteBudgetCsv(List<BudgetItem> pItems) {
  String clean(String pText) => pText.replaceAll(RegExp(r'[;\r\n]+'), ' ').trim();
  final vSorted = [...pItems]..sort((pA, pB) => pA.at.compareTo(pB.at));
  final vBuffer = StringBuffer('date;piece;nature;objet;montant\n');
  for (final vItem in vSorted) {
    vBuffer.writeln(
      '${vItem.at.year}-${_two(vItem.at.month)}-${_two(vItem.at.day)};${clean(vItem.room)};'
      '${vItem.kind.name};${clean(vItem.label)};${vItem.amount.toStringAsFixed(2).replaceAll('.', ',')}',
    );
  }

  return vBuffer.toString();
}
