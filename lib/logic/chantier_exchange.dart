/// Échange des dépenses de chantier avec Atelier (voir `docs/echange-chantier.md`) : un fichier JSON
/// que les deux applis lisent et écrivent. Atelier garde le budget global et les tickets ; Home
/// ajoute les achats faits pour une pièce. Chaque dépense a un identifiant stable : la reprendre
/// deux fois ne la double pas, et une dépense reçue de l'autre appli ne lui est pas renvoyée.
library;

import 'dart:convert';

import 'site_budget.dart';

const chantierFormat = 'chantier-depenses';

/// Pièce des dépenses d'Atelier qui ne disent pas de quelle pièce elles viennent.
const atelierRoomName = 'Atelier';

String _two(int pValue) => pValue.toString().padLeft(2, '0');

String _day(DateTime pAt) => '${pAt.year}-${_two(pAt.month)}-${_two(pAt.day)}';

/// Fichier à donner à Atelier : les dépenses saisies dans Home (pas celles venues d'Atelier) et le
/// budget prévu de chaque pièce.
String chantierExportJson(SiteBudgetData pData, DateTime pNow) => jsonEncode({
  'format': chantierFormat,
  'version': 1,
  'source': 'home',
  'exportedAt': pNow.toIso8601String(),
  'plannedByRoom': pData.planned,
  'expenses': [
    for (final vItem in pData.items)
      if (!vItem.id.startsWith('atelier:'))
        {
          'id': vItem.id,
          'date': _day(vItem.at),
          'room': vItem.room,
          'label': vItem.label,
          'amount': vItem.amount,
          'kind': vItem.kind.name,
        },
  ],
});

/// Ce qu'un fichier d'échange apporte : des dépenses, et le budget prévu par pièce quand c'est un
/// fichier de Home.
class ChantierImport {
  const ChantierImport({required this.items, required this.planned});

  final List<BudgetItem> items;
  final Map<String, double> planned;
}

/// Lit un fichier d'échange. Null quand ce n'est pas du JSON, pas le bon format ou une autre
/// version. Une ligne illisible ou à montant nul est ignorée. Les dépenses d'Atelier reçoivent un
/// identifiant préfixé `atelier:` et la pièce « Atelier » quand elles n'en disent pas.
ChantierImport? parseChantierExchange(String pText) {
  final Object? vRoot;
  try {
    vRoot = jsonDecode(pText);
  } on FormatException {
    return null;
  }
  if (vRoot is! Map<String, dynamic> ||
      vRoot['format'] != chantierFormat ||
      vRoot['version'] != 1 ||
      vRoot['expenses'] is! List) {
    return null;
  }
  final vFromAtelier = vRoot['source'] == 'atelier';
  final rItems = <BudgetItem>[];
  for (final vEntry in vRoot['expenses'] as List) {
    if (vEntry is! Map<String, dynamic>) {
      continue;
    }
    final vId = vEntry['id'];
    final vAt = vEntry['date'] is String ? DateTime.tryParse(vEntry['date'] as String) : null;
    final vLabel = vEntry['label'];
    final vAmount = vEntry['amount'];
    if (vId is! String ||
        vId.isEmpty ||
        vAt == null ||
        vLabel is! String ||
        vLabel.trim().isEmpty ||
        vAmount is! num ||
        !(vAmount > 0) ||
        !vAmount.isFinite) {
      continue;
    }
    final vRoom = vEntry['room'];
    rItems.add(
      BudgetItem(
        at: DateTime(vAt.year, vAt.month, vAt.day),
        room: vRoom is String && vRoom.trim().isNotEmpty ? vRoom.trim() : atelierRoomName,
        label: vLabel.trim(),
        amount: vAmount.toDouble(),
        kind: ExpenseKind.values.firstWhere(
          (pKind) => pKind.name == vEntry['kind'],
          orElse: () => ExpenseKind.other,
        ),
        id: vFromAtelier && !vId.startsWith('atelier:') ? 'atelier:$vId' : vId,
      ),
    );
  }
  final rPlanned = <String, double>{};
  final vPlanned = vRoot['plannedByRoom'];
  if (!vFromAtelier && vPlanned is Map) {
    for (final vEntry in vPlanned.entries) {
      final vValue = vEntry.value;
      if (vEntry.key is String && vValue is num && vValue > 0 && vValue.isFinite) {
        rPlanned[vEntry.key as String] = vValue.toDouble();
      }
    }
  }

  return ChantierImport(items: rItems, planned: rPlanned);
}

/// Ajoute à [pData] les dépenses dont l'identifiant manque, et le budget prévu des pièces qui n'en
/// ont pas. Ce qui existe déjà n'est jamais remplacé.
({SiteBudgetData data, int added}) mergeChantier(SiteBudgetData pData, ChantierImport pImport) {
  final vKnown = {for (final vItem in pData.items) vItem.id};
  final vNew = <BudgetItem>[];
  for (final vItem in pImport.items) {
    if (vKnown.add(vItem.id)) {
      vNew.add(vItem);
    }
  }
  final vPlanned = {...pData.planned};
  var vPlannedChanged = false;
  for (final vEntry in pImport.planned.entries) {
    if (!vPlanned.containsKey(vEntry.key)) {
      vPlanned[vEntry.key] = vEntry.value;
      vPlannedChanged = true;
    }
  }
  if (vNew.isEmpty && !vPlannedChanged) {
    return (data: pData, added: 0);
  }

  return (
    data: SiteBudgetData(items: [...pData.items, ...vNew], planned: vPlanned),
    added: vNew.length,
  );
}
