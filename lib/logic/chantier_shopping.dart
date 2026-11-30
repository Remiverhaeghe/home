/// Liste de courses d'une pièce reçue d'Atelier (clé `shopping` du fichier d'échange, voir
/// `docs/echange-chantier.md`). Atelier calcule les quantités ; Home les affiche par pièce et garde
/// ce qui est déjà acheté. Chaque ligne a un identifiant stable : reprendre deux fois le même
/// fichier ne double rien.
library;

import 'dart:convert';

/// Une ligne de courses : un article, sa quantité et, si Atelier le connaît, son prix unitaire.
class CourseLine {
  const CourseLine({
    required this.id,
    required this.room,
    required this.label,
    required this.quantity,
    this.unitPrice,
    this.done = false,
  });

  final String id;
  final String room;
  final String label;
  final int quantity;

  /// Prix unitaire en euros ; null tant qu'Atelier ne le connaît pas.
  final double? unitPrice;

  /// Déjà acheté.
  final bool done;

  /// Prix de la ligne ; null sans prix unitaire.
  double? get total => unitPrice == null ? null : unitPrice! * quantity;

  CourseLine withDone(bool pDone) => CourseLine(
    id: id,
    room: room,
    label: label,
    quantity: quantity,
    unitPrice: unitPrice,
    done: pDone,
  );

  Map<String, Object> toJson() => {
    'id': id,
    'room': room,
    'label': label,
    'quantity': quantity,
    if (unitPrice != null) 'unitPrice': unitPrice!,
    'done': done,
  };
}

CourseLine? _line(Object? pRaw, String pRoom, {required bool pWithDone}) {
  if (pRaw is! Map<String, dynamic>) {
    return null;
  }
  final vId = pRaw['id'];
  final vLabel = pRaw['label'];
  final vQuantity = pRaw['quantity'];
  final vPrice = pRaw['unitPrice'];
  if (vId is! String ||
      vId.isEmpty ||
      vLabel is! String ||
      vLabel.trim().isEmpty ||
      vQuantity is! int ||
      vQuantity <= 0) {
    return null;
  }

  return CourseLine(
    id: vId,
    room: pRoom,
    label: vLabel.trim(),
    quantity: vQuantity,
    unitPrice: vPrice is num && vPrice > 0 && vPrice.isFinite ? vPrice.toDouble() : null,
    done: pWithDone && pRaw['done'] == true,
  );
}

/// Fichier `courses-chantier.json`, version 1.
String courseListJson(List<CourseLine> pLines) => jsonEncode({
  'version': 1,
  'lines': [for (final vLine in pLines) vLine.toJson()],
});

/// Relit le fichier ; un fichier abîmé ou d'une autre version est vide, une ligne illisible est
/// ignorée.
List<CourseLine> parseCourseList(String pText) {
  final Object? vRoot;
  try {
    vRoot = jsonDecode(pText);
  } on FormatException {
    return const [];
  }
  if (vRoot is! Map<String, dynamic> || vRoot['version'] != 1 || vRoot['lines'] is! List) {
    return const [];
  }
  final rLines = <CourseLine>[];
  for (final vRaw in vRoot['lines'] as List) {
    final vRoom = vRaw is Map<String, dynamic> ? vRaw['room'] : null;
    if (vRoom is! String || vRoom.isEmpty) {
      continue;
    }
    final vLine = _line(vRaw, vRoom, pWithDone: true);
    if (vLine != null) {
      rLines.add(vLine);
    }
  }

  return rLines;
}

/// Lignes de la clé `shopping` d'un fichier d'Atelier. Null quand la clé manque ou que le fichier
/// ne vient pas d'Atelier : le fichier ne dit rien des courses, la liste reste telle quelle.
List<CourseLine>? parseExchangeShopping(Map<String, dynamic> pRoot) {
  final vShopping = pRoot['shopping'];
  if (pRoot['source'] != 'atelier' || vShopping is! List) {
    return null;
  }
  final rLines = <CourseLine>[];
  for (final vRoomEntry in vShopping) {
    if (vRoomEntry is! Map<String, dynamic>) {
      continue;
    }
    final vRoom = vRoomEntry['room'];
    final vLines = vRoomEntry['lines'];
    if (vRoom is! String || vRoom.trim().isEmpty || vLines is! List) {
      continue;
    }
    for (final vRaw in vLines) {
      final vLine = _line(vRaw, vRoom.trim(), pWithDone: false);
      if (vLine != null) {
        rLines.add(vLine);
      }
    }
  }

  return rLines;
}

/// Met la liste connue à jour d'après [pIncoming], la liste complète d'Atelier : une ligne déjà
/// connue prend la quantité et le prix reçus mais garde son état « acheté », une nouvelle s'ajoute,
/// une ligne qui n'est plus dans le fichier disparaît sauf si elle est déjà achetée.
List<CourseLine> mergeCourses(List<CourseLine> pKnown, List<CourseLine> pIncoming) {
  final vKnown = {for (final vLine in pKnown) vLine.id: vLine};
  final vIds = <String>{};
  final rLines = <CourseLine>[];
  for (final vLine in pIncoming) {
    if (vIds.add(vLine.id)) {
      rLines.add(vLine.withDone(vKnown[vLine.id]?.done ?? false));
    }
  }
  for (final vLine in pKnown) {
    if (vLine.done && !vIds.contains(vLine.id)) {
      rLines.add(vLine);
    }
  }

  return rLines;
}

/// Lignes d'une pièce, dans l'ordre reçu.
List<CourseLine> coursesOfRoom(List<CourseLine> pLines, String pRoom) => [
  for (final vLine in pLines)
    if (vLine.room == pRoom) vLine,
];

/// Prix des lignes pas encore achetées ; [incomplete] vaut true quand l'une d'elles n'a pas de prix.
({double total, bool incomplete}) coursesRemaining(List<CourseLine> pLines) {
  var vTotal = 0.0;
  var vIncomplete = false;
  for (final vLine in pLines) {
    if (vLine.done) {
      continue;
    }
    final vPrice = vLine.total;
    if (vPrice == null) {
      vIncomplete = true;
    } else {
      vTotal += vPrice;
    }
  }

  return (total: vTotal, incomplete: vIncomplete);
}
