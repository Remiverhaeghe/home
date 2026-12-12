/// Icône d'une pièce : une trentaine de choix, rangés par clé stable dans `icones-pieces.json`.
/// Sans choix, l'icône se devine d'après le nom de la pièce.
library;

enum RoomIconKey {
  living,
  bedroom,
  kids,
  kitchen,
  dining,
  bathroom,
  toilet,
  office,
  garage,
  cellar,
  attic,
  hall,
  laundry,
  gym,
  terrace,
  garden,
  stairs,
  library,
  pantry,
  boiler,
  outside,
  other,
}

RoomIconKey? roomIconKeyOf(String? pName) {
  for (final vKey in RoomIconKey.values) {
    if (vKey.name == pName) {
      return vKey;
    }
  }

  return null;
}

String _plain(String pText) {
  const vFrom = 'àâäéèêëîïôöùûüç';
  const vTo = 'aaaeeeeiioouuuc';
  var rText = pText.toLowerCase();
  for (var vIndex = 0; vIndex < vFrom.length; vIndex++) {
    rText = rText.replaceAll(vFrom[vIndex], vTo[vIndex]);
  }

  return rText;
}

/// Mots du nom d'une pièce et l'icône qu'ils évoquent. L'ordre compte : « chambre des enfants » est
/// une chambre d'enfant avant d'être une chambre.
const _guesses = <(List<String>, RoomIconKey)>[
  (['enfant', 'bebe', 'nursery'], RoomIconKey.kids),
  (['chambre', 'parent', 'dortoir'], RoomIconKey.bedroom),
  (['salle a manger', 'manger'], RoomIconKey.dining),
  (['cuisine'], RoomIconKey.kitchen),
  (['bain', 'douche', 'sdb'], RoomIconKey.bathroom),
  (['wc', 'toilette'], RoomIconKey.toilet),
  (['bureau', 'office'], RoomIconKey.office),
  (['garage'], RoomIconKey.garage),
  (['cave', 'sous-sol', 'sous sol'], RoomIconKey.cellar),
  (['grenier', 'comble'], RoomIconKey.attic),
  (['entree', 'couloir', 'hall', 'palier'], RoomIconKey.hall),
  (['buanderie', 'lingerie', 'lessive'], RoomIconKey.laundry),
  (['sport', 'gym', 'fitness'], RoomIconKey.gym),
  (['terrasse', 'veranda', 'balcon'], RoomIconKey.terrace),
  (['jardin'], RoomIconKey.garden),
  (['escalier'], RoomIconKey.stairs),
  (['biblioth', 'livre'], RoomIconKey.library),
  (['cellier', 'garde-manger', 'garde manger'], RoomIconKey.pantry),
  (['chaufferie', 'chaudiere'], RoomIconKey.boiler),
  (['dehors', 'exterieur'], RoomIconKey.outside),
  (['salon', 'sejour', 'living', 'salle de vie'], RoomIconKey.living),
];

/// Icône évoquée par le nom d'une pièce, [RoomIconKey.other] quand rien ne la désigne.
RoomIconKey guessRoomIcon(String pRoom) {
  final vName = _plain(pRoom);
  for (final (vWords, vKey) in _guesses) {
    if (vWords.any(vName.contains)) {
      return vKey;
    }
  }

  return RoomIconKey.other;
}
